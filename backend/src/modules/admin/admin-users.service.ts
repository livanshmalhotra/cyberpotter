import { HttpStatus, Injectable } from '@nestjs/common';
import type { Prisma } from '@prisma/client';
import { Clock } from '../../common/clock';
import { CryptoService } from '../../common/crypto.service';
import { MINOR_AGE_BANDS } from '../../common/enums';
import { ApiError } from '../../common/errors';
import { maskPhone, normalizeIndianMobile } from '../../common/phone';
import { PrismaService } from '../../common/prisma.service';
import { UsersService } from '../users/users.service';
import type { AuthAdmin } from './admin.guard';
import { AuditService } from './audit.service';

const PAGE_SIZE = 50;

const notFound = () =>
  new ApiError(HttpStatus.NOT_FOUND, 'NOT_FOUND', "That user doesn't exist.");

/**
 * App users as staff see them: phone numbers are always masked, and there is
 * no way to read a full number here.
 */
@Injectable()
export class AdminUsersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly crypto: CryptoService,
    private readonly users: UsersService,
    private readonly audit: AuditService,
    private readonly clock: Clock,
  ) {}

  async list(q: {
    q?: string;
    userType?: string;
    ageBand?: string;
    status?: string;
    page: number;
  }) {
    const where: Prisma.UserWhereInput = {
      status: q.status ?? { in: ['active', 'suspended'] },
      ...(q.userType ? { userType: q.userType } : {}),
      ...(q.ageBand ? { ageBand: q.ageBand } : {}),
    };
    const search = q.q?.trim();
    if (search) {
      const phone = normalizeIndianMobile(search);
      if (phone) where.phoneHash = this.crypto.phoneHash(phone);
      else
        where.OR = [
          { name: { contains: search, mode: 'insensitive' } },
          { institute: { name: { contains: search, mode: 'insensitive' } } },
        ];
    }
    const [rows, total] = await Promise.all([
      this.prisma.user.findMany({
        where,
        include: {
          institute: true,
          consents: { orderBy: { createdAt: 'desc' }, take: 1 },
          sessions: {
            orderBy: { lastUsedAt: 'desc' },
            take: 1,
            select: { lastUsedAt: true },
          },
        },
        orderBy: { createdAt: 'desc' },
        skip: (q.page - 1) * PAGE_SIZE,
        take: PAGE_SIZE,
      }),
      this.prisma.user.count({ where }),
    ]);
    return {
      total,
      page: q.page,
      pageSize: PAGE_SIZE,
      items: rows.map((u) => ({
        id: u.id,
        name: u.name,
        phoneMasked: u.phoneEnc
          ? maskPhone(this.crypto.decrypt(u.phoneEnc))
          : '',
        userType: u.userType,
        ageBand: u.ageBand,
        minor: u.ageBand != null && MINOR_AGE_BANDS.includes(u.ageBand),
        guardianConsent: u.consents[0]?.status ?? 'none',
        language: u.language,
        seniorMode: u.seniorMode,
        institute: u.institute
          ? {
              category: u.institute.category,
              name: u.institute.name,
              city: u.institute.city,
            }
          : null,
        status: u.status,
        createdAt: u.createdAt.toISOString(),
        lastActiveAt: u.sessions[0]?.lastUsedAt.toISOString() ?? null,
      })),
    };
  }

  private async find(id: string) {
    const u = await this.prisma.user.findUnique({ where: { id } });
    if (!u || u.status === 'deleted') throw notFound();
    return u;
  }

  /** Pauses the account: every device is signed out and sign-in is refused. */
  async suspend(who: AuthAdmin, id: string) {
    const u = await this.find(id);
    if (u.status === 'suspended') return;
    const now = this.clock.now();
    await this.prisma.$transaction([
      this.prisma.user.update({ where: { id }, data: { status: 'suspended' } }),
      this.prisma.session.updateMany({
        where: { userId: id, revokedAt: null },
        data: { revokedAt: now, revokeReason: 'suspended' },
      }),
      this.audit.entry(who, {
        action: 'user.suspend',
        targetType: 'user',
        targetId: id,
        before: { status: u.status },
        after: { status: 'suspended' },
      }),
    ]);
  }

  async reactivate(who: AuthAdmin, id: string) {
    const u = await this.find(id);
    if (u.status === 'active') return;
    await this.prisma.$transaction([
      this.prisma.user.update({ where: { id }, data: { status: 'active' } }),
      this.audit.entry(who, {
        action: 'user.reactivate',
        targetType: 'user',
        targetId: id,
        before: { status: u.status },
        after: { status: 'active' },
      }),
    ]);
  }

  /** Same erase as the user's own "Delete my account". */
  async remove(who: AuthAdmin, id: string) {
    const u = await this.find(id);
    await this.users.erase(id, 'deleted_by_staff');
    await this.audit.record(who, {
      action: 'user.delete',
      targetType: 'user',
      targetId: id,
      before: { status: u.status },
    });
  }
}
