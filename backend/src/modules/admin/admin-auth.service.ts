import { HttpStatus, Inject, Injectable, Logger } from '@nestjs/common';
import type { Admin } from '@prisma/client';
import { randomBytes } from 'node:crypto';
import { Clock } from '../../common/clock';
import { ENV, type Env } from '../../config/env';
import { CryptoService } from '../../common/crypto.service';
import { ApiError } from '../../common/errors';
import { KvStore } from '../../common/kv.store';
import { PrismaService } from '../../common/prisma.service';
import { RateLimiter } from '../../common/rate-limiter';
import {
  DUMMY_HASH,
  hashPassword,
  easyPasswordProblem,
  passwordProblem,
  verifyPassword,
} from '../../common/password';
import { newTotpSecret, otpauthUri, verifyTotp } from '../../common/totp';
import {
  ADMIN_TOKEN_PREFIX,
  type AuthAdmin,
  permissionsFor,
  ROLE_LABELS,
  type AdminRole,
} from './admin.guard';
import { AuditService } from './audit.service';

/** Staff sign-in lasts 12 hours, then they sign in again. */
export const ADMIN_SESSION_HOURS = 12;
const TICKET_TTL_SEC = 10 * 60;
const MAX_CODE_TRIES = 5;

type Stage = 'change_password' | 'setup_2fa' | 'verify_2fa';

interface Ticket {
  adminId: string;
  stage: Stage;
  client: 'web' | 'app';
  tries: number;
}

export interface LoginStep {
  ticket: string;
  next: Stage;
  email: string;
  /** Only for setup_2fa: the key to add to an authenticator app. */
  setup?: { secret: string; otpauthUri: string };
}

const badLogin = () =>
  new ApiError(
    HttpStatus.UNAUTHORIZED,
    'BAD_LOGIN',
    "That email and password don't match a staff account.",
  );

const ticketGone = () =>
  new ApiError(
    HttpStatus.UNAUTHORIZED,
    'LOGIN_EXPIRED',
    'This sign-in has expired. Please start again.',
  );

export interface SessionResult {
  token: string;
  expiresAt: string;
  admin: ReturnType<typeof adminView>;
}

export function adminView(a: Admin) {
  return {
    id: a.id,
    email: a.email,
    name: a.name,
    role: a.role,
    roleLabel: ROLE_LABELS[a.role as AdminRole] ?? a.role,
    permissions: permissionsFor(a.role),
  };
}

@Injectable()
export class AdminAuthService {
  private readonly log = new Logger('AdminAuth');

  constructor(
    private readonly prisma: PrismaService,
    private readonly crypto: CryptoService,
    private readonly kv: KvStore,
    private readonly limiter: RateLimiter,
    private readonly audit: AuditService,
    private readonly clock: Clock,
    @Inject(ENV) private readonly env: Env,
  ) {}

  /** Development only (ADMIN_EASY_LOGIN): email and password are enough. */
  get easyLogin(): boolean {
    return this.env.adminEasyLogin;
  }

  private ticketKey(ticket: string) {
    return `adm:ticket:${CryptoService.sha256(ticket)}`;
  }

  private async loadTicket(ticket: string): Promise<Ticket> {
    const t = await this.kv.getJson<Ticket>(this.ticketKey(ticket));
    if (!t) throw ticketGone();
    return t;
  }

  /** Works out the next step and stores the ticket for it. */
  private async step(
    admin: Admin,
    ticket: string,
    client: Ticket['client'],
  ): Promise<LoginStep> {
    let next: Stage = 'verify_2fa';
    let setup: LoginStep['setup'];
    if (admin.mustChangePassword) next = 'change_password';
    else if (!admin.totpEnabled) {
      next = 'setup_2fa';
      // A fresh key each time until it's confirmed with a code.
      const secret = newTotpSecret();
      await this.prisma.admin.update({
        where: { id: admin.id },
        data: {
          totpSecretEnc: this.crypto.encrypt(secret),
          totpLastStep: null,
        },
      });
      setup = { secret, otpauthUri: otpauthUri(secret, admin.email) };
    }
    await this.kv.setJson(
      this.ticketKey(ticket),
      { adminId: admin.id, stage: next, client, tries: 0 } satisfies Ticket,
      TICKET_TTL_SEC,
    );
    return { ticket, next, email: admin.email, ...(setup ? { setup } : {}) };
  }

  async login(
    emailInput: string,
    password: string,
    client: Ticket['client'],
    ip: string,
  ): Promise<LoginStep | SessionResult> {
    const email = emailInput.trim().toLowerCase();
    const failLimits = [
      {
        key: `adm:fail:email:${CryptoService.sha256(email)}`,
        max: 8,
        windowSec: 15 * 60,
        message:
          'Too many wrong passwords for this account. Please wait 15 minutes.',
      },
      {
        key: `adm:fail:ip:${ip}`,
        max: 30,
        windowSec: 15 * 60,
        message:
          'Too many sign-in attempts from this network. Please wait 15 minutes.',
      },
    ];
    await this.limiter.check(...failLimits);

    const admin = await this.prisma.admin.findUnique({ where: { email } });
    const ok = await verifyPassword(
      password,
      admin?.passwordHash ?? DUMMY_HASH,
    );
    if (!admin || !ok) {
      await this.limiter.hit(...failLimits).catch(() => undefined);
      this.log.warn(`Failed staff sign-in from ${ip}`);
      throw badLogin();
    }
    if (admin.status !== 'active')
      throw new ApiError(
        HttpStatus.FORBIDDEN,
        'ADMIN_DISABLED',
        'This staff account is turned off. Ask a super admin to turn it back on.',
      );
    if (this.easyLogin) return this.startSession(admin, client, 'auth.login');
    return this.step(admin, randomBytes(24).toString('base64url'), client);
  }

  async changePasswordWithTicket(ticket: string, newPassword: string) {
    const t = await this.loadTicket(ticket);
    if (t.stage !== 'change_password') throw ticketGone();
    const admin = await this.prisma.admin.findUniqueOrThrow({
      where: { id: t.adminId },
    });
    await this.setPassword(admin, newPassword);
    const updated = await this.prisma.admin.findUniqueOrThrow({
      where: { id: admin.id },
    });
    await this.audit.record(
      { adminId: admin.id, email: admin.email },
      { action: 'auth.password_set', targetType: 'admin', targetId: admin.id },
    );
    return this.step(updated, ticket, t.client);
  }

  private async setPassword(admin: Admin, newPassword: string) {
    const problem = this.easyLogin
      ? easyPasswordProblem(newPassword)
      : passwordProblem(newPassword, admin.email);
    if (problem)
      throw new ApiError(HttpStatus.BAD_REQUEST, 'VALIDATION', problem, {
        fields: { newPassword: problem },
      });
    if (await verifyPassword(newPassword, admin.passwordHash))
      throw new ApiError(
        HttpStatus.BAD_REQUEST,
        'VALIDATION',
        'Choose a new password, not the current one.',
        { fields: { newPassword: 'Choose a new password.' } },
      );
    await this.prisma.admin.update({
      where: { id: admin.id },
      data: {
        passwordHash: await hashPassword(newPassword),
        mustChangePassword: false,
      },
    });
  }

  async verifyCode(ticket: string, code: string) {
    const t = await this.loadTicket(ticket);
    if (t.stage !== 'setup_2fa' && t.stage !== 'verify_2fa') throw ticketGone();
    const admin = await this.prisma.admin.findUniqueOrThrow({
      where: { id: t.adminId },
    });
    if (!admin.totpSecretEnc || admin.status !== 'active') throw ticketGone();

    const now = this.clock.now();
    const step = verifyTotp(
      this.crypto.decrypt(admin.totpSecretEnc),
      code,
      now.getTime(),
      admin.totpLastStep,
    );
    if (step == null) {
      t.tries += 1;
      if (t.tries >= MAX_CODE_TRIES) {
        await this.kv.del(this.ticketKey(ticket));
        throw new ApiError(
          HttpStatus.UNAUTHORIZED,
          'LOGIN_EXPIRED',
          'Too many wrong codes. Please sign in again.',
        );
      }
      await this.kv.setJson(this.ticketKey(ticket), t, TICKET_TTL_SEC);
      throw new ApiError(
        HttpStatus.BAD_REQUEST,
        'BAD_CODE',
        `That code didn't work. Check the time on your phone and use the newest code. ${MAX_CODE_TRIES - t.tries} tries left.`,
      );
    }
    await this.kv.del(this.ticketKey(ticket));

    return this.startSession(
      admin,
      t.client,
      t.stage === 'setup_2fa' ? 'auth.2fa_setup' : 'auth.login',
      { totpEnabled: true, totpLastStep: step },
    );
  }

  /** Issues a staff session token (12 hours) and records the sign-in. */
  private async startSession(
    admin: Admin,
    client: Ticket['client'],
    action: 'auth.login' | 'auth.2fa_setup',
    extra: { totpEnabled?: boolean; totpLastStep?: number } = {},
  ): Promise<SessionResult> {
    const now = this.clock.now();
    const token = ADMIN_TOKEN_PREFIX + randomBytes(32).toString('base64url');
    const expiresAt = new Date(now.getTime() + ADMIN_SESSION_HOURS * 3600_000);
    const [updated] = await this.prisma.$transaction([
      this.prisma.admin.update({
        where: { id: admin.id },
        data: { ...extra, lastLoginAt: now },
      }),
      this.prisma.adminSession.create({
        data: {
          adminId: admin.id,
          tokenHash: CryptoService.sha256(token),
          client,
          expiresAt,
          createdAt: now,
          lastUsedAt: now,
        },
      }),
      this.audit.entry(
        { adminId: admin.id, email: admin.email },
        {
          action,
          targetType: 'admin',
          targetId: admin.id,
          after: { client, ...(this.easyLogin ? { easyLogin: true } : {}) },
        },
      ),
    ]);
    return {
      token,
      expiresAt: expiresAt.toISOString(),
      admin: adminView(updated),
    };
  }

  async me(who: AuthAdmin) {
    return adminView(
      await this.prisma.admin.findUniqueOrThrow({ where: { id: who.adminId } }),
    );
  }

  async logout(who: AuthAdmin) {
    await this.prisma.adminSession.update({
      where: { id: who.sessionId },
      data: { revokedAt: this.clock.now() },
    });
  }

  /** Signed in already: change own password; other sessions are signed out. */
  async changeOwnPassword(
    who: AuthAdmin,
    currentPassword: string,
    newPassword: string,
  ) {
    const admin = await this.prisma.admin.findUniqueOrThrow({
      where: { id: who.adminId },
    });
    if (!(await verifyPassword(currentPassword, admin.passwordHash)))
      throw new ApiError(
        HttpStatus.BAD_REQUEST,
        'VALIDATION',
        "Your current password isn't right.",
        { fields: { currentPassword: "This isn't right." } },
      );
    await this.setPassword(admin, newPassword);
    await this.prisma.$transaction([
      this.prisma.adminSession.updateMany({
        where: {
          adminId: admin.id,
          revokedAt: null,
          id: { not: who.sessionId },
        },
        data: { revokedAt: this.clock.now() },
      }),
      this.audit.entry(who, {
        action: 'auth.password_change',
        targetType: 'admin',
        targetId: admin.id,
      }),
    ]);
  }
}
