import { HttpStatus, Inject, Injectable } from '@nestjs/common';
import type { Admin } from '@prisma/client';
import { Clock } from '../../common/clock';
import { ApiError } from '../../common/errors';
import {
  easyPasswordProblem,
  hashPassword,
  passwordProblem,
  temporaryPassword,
} from '../../common/password';
import { ENV, type Env } from '../../config/env';
import { PrismaService } from '../../common/prisma.service';
import { ADMIN_ROLES, type AuthAdmin } from './admin.guard';
import { adminView } from './admin-auth.service';
import { AuditService } from './audit.service';

const notFound = () =>
  new ApiError(
    HttpStatus.NOT_FOUND,
    'NOT_FOUND',
    "That staff account doesn't exist.",
  );

function staffRow(a: Admin) {
  return {
    ...adminView(a),
    status: a.status,
    twoStepOn: a.totpEnabled,
    mustChangePassword: a.mustChangePassword,
    lastLoginAt: a.lastLoginAt?.toISOString() ?? null,
    createdAt: a.createdAt.toISOString(),
  };
}

/** Staff accounts. Only super admins reach this. */
@Injectable()
export class AdminsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly audit: AuditService,
    private readonly clock: Clock,
    @Inject(ENV) private readonly env: Env,
  ) {}

  /**
   * The password a super admin chose for someone, or a random temporary one.
   * A chosen password is checked by the same rules as staff's own.
   */
  private passwordFor(email: string, chosen?: string) {
    if (!chosen) return temporaryPassword();
    const problem = this.env.adminEasyLogin
      ? easyPasswordProblem(chosen)
      : passwordProblem(chosen, email);
    if (problem)
      throw new ApiError(HttpStatus.BAD_REQUEST, 'VALIDATION', problem, {
        fields: { password: problem },
      });
    return chosen;
  }

  async list() {
    const rows = await this.prisma.admin.findMany({
      orderBy: { createdAt: 'asc' },
    });
    return { items: rows.map(staffRow) };
  }

  /** Returns a temporary password, shown once. It must be changed at first sign-in. */
  async create(
    who: AuthAdmin,
    dto: { email: string; name: string; role: string; password?: string },
  ) {
    const email = dto.email.trim().toLowerCase();
    if (await this.prisma.admin.findUnique({ where: { email } }))
      throw new ApiError(
        HttpStatus.CONFLICT,
        'ADMIN_EXISTS',
        'There is already a staff account with that email.',
        { fields: { email: 'Already in use.' } },
      );
    const password = this.passwordFor(email, dto.password);
    const admin = await this.prisma.admin.create({
      data: {
        email,
        name: dto.name.trim(),
        role: dto.role,
        passwordHash: await hashPassword(password),
        mustChangePassword: true,
      },
    });
    await this.audit.record(who, {
      action: 'admin.create',
      targetType: 'admin',
      targetId: admin.id,
      after: { email, name: admin.name, role: admin.role },
    });
    return { admin: staffRow(admin), temporaryPassword: password };
  }

  private async find(id: string) {
    const a = await this.prisma.admin.findUnique({ where: { id } });
    if (!a) throw notFound();
    return a;
  }

  /** There must always be at least one active super admin. */
  private async keepOneSuper(
    target: Admin,
    change: { role?: string; status?: string },
  ) {
    const losesSuper =
      target.role === 'super' &&
      target.status === 'active' &&
      ((change.role && change.role !== 'super') ||
        (change.status && change.status !== 'active'));
    if (!losesSuper) return;
    const supers = await this.prisma.admin.count({
      where: { role: 'super', status: 'active' },
    });
    if (supers <= 1)
      throw new ApiError(
        HttpStatus.CONFLICT,
        'LAST_SUPER_ADMIN',
        'Keep at least one active super admin. Make someone else a super admin first.',
      );
  }

  async update(
    who: AuthAdmin,
    id: string,
    dto: { name?: string; role?: string; status?: string },
  ) {
    const a = await this.find(id);
    if (id === who.adminId && (dto.role || dto.status))
      throw new ApiError(
        HttpStatus.CONFLICT,
        'SELF_CHANGE',
        "You can't change your own role or turn off your own account.",
      );
    if (dto.role && !(ADMIN_ROLES as readonly string[]).includes(dto.role))
      throw new ApiError(
        HttpStatus.BAD_REQUEST,
        'VALIDATION',
        'Choose a role.',
      );
    await this.keepOneSuper(a, dto);
    const data = {
      ...(dto.name ? { name: dto.name.trim() } : {}),
      ...(dto.role ? { role: dto.role } : {}),
      ...(dto.status ? { status: dto.status } : {}),
    };
    const now = this.clock.now();
    const [updated] = await this.prisma.$transaction([
      this.prisma.admin.update({ where: { id }, data }),
      // A role change or a turned-off account takes effect straight away.
      ...(dto.role || dto.status === 'disabled'
        ? [
            this.prisma.adminSession.updateMany({
              where: { adminId: id, revokedAt: null },
              data: { revokedAt: now },
            }),
          ]
        : []),
      this.audit.entry(who, {
        action: 'admin.update',
        targetType: 'admin',
        targetId: id,
        before: { name: a.name, role: a.role, status: a.status },
        after: data,
      }),
    ]);
    return staffRow(updated);
  }

  async resetPassword(who: AuthAdmin, id: string, chosen?: string) {
    const a = await this.find(id);
    const password = this.passwordFor(a.email, chosen);
    await this.prisma.$transaction([
      this.prisma.admin.update({
        where: { id },
        data: {
          passwordHash: await hashPassword(password),
          mustChangePassword: true,
        },
      }),
      this.prisma.adminSession.updateMany({
        where: { adminId: id, revokedAt: null },
        data: { revokedAt: this.clock.now() },
      }),
      this.audit.entry(who, {
        action: 'admin.reset_password',
        targetType: 'admin',
        targetId: a.id,
      }),
    ]);
    return { temporaryPassword: password };
  }

  /** For a lost phone: they set up the authenticator again at next sign-in. */
  async resetTwoStep(who: AuthAdmin, id: string) {
    const a = await this.find(id);
    await this.prisma.$transaction([
      this.prisma.admin.update({
        where: { id },
        data: { totpEnabled: false, totpSecretEnc: null, totpLastStep: null },
      }),
      this.prisma.adminSession.updateMany({
        where: { adminId: id, revokedAt: null },
        data: { revokedAt: this.clock.now() },
      }),
      this.audit.entry(who, {
        action: 'admin.reset_2fa',
        targetType: 'admin',
        targetId: a.id,
      }),
    ]);
  }
}
