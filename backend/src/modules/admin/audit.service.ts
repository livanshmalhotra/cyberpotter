import { Injectable } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { Clock } from '../../common/clock';
import { PrismaService } from '../../common/prisma.service';
import type { AuthAdmin } from './admin.guard';

export interface AuditEntry {
  action: string;
  targetType?: string;
  targetId?: string | null;
  before?: unknown;
  after?: unknown;
}

const json = (v: unknown) =>
  v === undefined || v === null
    ? Prisma.DbNull
    : (JSON.parse(JSON.stringify(v)) as Prisma.InputJsonValue);

/** Every staff change writes a row here. Rows are never edited or deleted. */
@Injectable()
export class AuditService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly clock: Clock,
  ) {}

  /** For use inside a transaction together with the change itself. */
  entry(who: Pick<AuthAdmin, 'adminId' | 'email'>, e: AuditEntry) {
    return this.prisma.auditLog.create({
      data: {
        adminId: who.adminId,
        adminEmail: who.email,
        action: e.action,
        targetType: e.targetType ?? null,
        targetId: e.targetId ?? null,
        before: json(e.before),
        after: json(e.after),
        createdAt: this.clock.now(),
      },
    });
  }

  async record(who: Pick<AuthAdmin, 'adminId' | 'email'>, e: AuditEntry) {
    await this.entry(who, e);
  }

  async list(q: {
    page: number;
    action?: string;
    targetType?: string;
    targetId?: string;
    adminEmail?: string;
  }) {
    const where: Prisma.AuditLogWhereInput = {
      ...(q.action ? { action: { startsWith: q.action } } : {}),
      ...(q.targetType ? { targetType: q.targetType } : {}),
      ...(q.targetId ? { targetId: q.targetId } : {}),
      ...(q.adminEmail
        ? { adminEmail: { contains: q.adminEmail, mode: 'insensitive' } }
        : {}),
    };
    const pageSize = 50;
    const [rows, total] = await Promise.all([
      this.prisma.auditLog.findMany({
        where,
        orderBy: { id: 'desc' },
        skip: (q.page - 1) * pageSize,
        take: pageSize,
      }),
      this.prisma.auditLog.count({ where }),
    ]);
    return {
      total,
      page: q.page,
      pageSize,
      items: rows.map((r) => ({
        id: r.id.toString(),
        adminEmail: r.adminEmail,
        action: r.action,
        targetType: r.targetType,
        targetId: r.targetId,
        before: r.before,
        after: r.after,
        createdAt: r.createdAt.toISOString(),
      })),
    };
  }
}
