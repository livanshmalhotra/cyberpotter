import {
  CanActivate,
  createParamDecorator,
  ExecutionContext,
  HttpStatus,
  Injectable,
  SetMetadata,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import type { Request } from 'express';
import { Clock } from '../../common/clock';
import { CryptoService } from '../../common/crypto.service';
import { ApiError } from '../../common/errors';
import { PrismaService } from '../../common/prisma.service';

export const ADMIN_ROLES = ['super', 'content', 'expert', 'analytics'] as const;
export type AdminRole = (typeof ADMIN_ROLES)[number];

export const ROLE_LABELS: Record<AdminRole, string> = {
  super: 'Super admin',
  content: 'Content manager',
  expert: 'Expert coordinator',
  analytics: 'Analytics viewer',
};

/** What each role may do. The server checks this on every admin route. */
export const PERMISSIONS = {
  'analytics.read': ['super', 'content', 'expert', 'analytics'],
  'content.read': ['super', 'content', 'expert', 'analytics'],
  'content.write': ['super', 'content'],
  'users.read': ['super', 'expert'],
  'users.manage': ['super'],
  'admins.manage': ['super'],
  'audit.read': ['super'],
} as const satisfies Record<string, readonly AdminRole[]>;
export type Permission = keyof typeof PERMISSIONS;

export function permissionsFor(role: string): Permission[] {
  return (Object.keys(PERMISSIONS) as Permission[]).filter((p) =>
    (PERMISSIONS[p] as readonly string[]).includes(role),
  );
}

export interface AuthAdmin {
  adminId: string;
  sessionId: string;
  email: string;
  name: string;
  role: AdminRole;
}

type AdminRequest = Request & { admin?: AuthAdmin };

const NEEDS = 'adminPermission';
/** Limits a route to roles that hold this permission. */
export const Needs = (permission: Permission) => SetMetadata(NEEDS, permission);

export const CurrentAdmin = createParamDecorator(
  (_: unknown, ctx: ExecutionContext) =>
    ctx.switchToHttp().getRequest<AdminRequest>().admin,
);

export const ADMIN_TOKEN_PREFIX = 'cpa_';

const signInAgain = (message = 'Please sign in to the admin panel again.') =>
  new ApiError(HttpStatus.UNAUTHORIZED, 'ADMIN_UNAUTHORIZED', message);

/**
 * Staff tokens are random strings, not JWTs, and live in admin_sessions, so
 * an app user's token can never pass here and a sign-out or a disabled
 * account takes effect at once.
 */
@Injectable()
export class AdminGuard implements CanActivate {
  constructor(
    private readonly prisma: PrismaService,
    private readonly reflector: Reflector,
    private readonly clock: Clock,
  ) {}

  async canActivate(ctx: ExecutionContext): Promise<boolean> {
    const req = ctx.switchToHttp().getRequest<AdminRequest>();
    const header = req.headers.authorization;
    if (!header?.startsWith(`Bearer ${ADMIN_TOKEN_PREFIX}`))
      throw signInAgain('Please sign in to the admin panel.');

    const session = await this.prisma.adminSession.findUnique({
      where: { tokenHash: CryptoService.sha256(header.slice(7)) },
      include: { admin: true },
    });
    const now = this.clock.now();
    if (
      !session ||
      session.revokedAt ||
      session.expiresAt <= now ||
      session.admin.status !== 'active'
    )
      throw signInAgain();

    const permission = this.reflector.getAllAndOverride<Permission>(NEEDS, [
      ctx.getHandler(),
      ctx.getClass(),
    ]);
    if (
      permission &&
      !(PERMISSIONS[permission] as readonly string[]).includes(
        session.admin.role,
      )
    ) {
      throw new ApiError(
        HttpStatus.FORBIDDEN,
        'FORBIDDEN',
        "Your role doesn't allow this. Ask a super admin if you need it.",
      );
    }

    // Record activity at most once a minute.
    if (now.getTime() - session.lastUsedAt.getTime() > 60_000) {
      await this.prisma.adminSession.update({
        where: { id: session.id },
        data: { lastUsedAt: now },
      });
    }
    req.admin = {
      adminId: session.admin.id,
      sessionId: session.id,
      email: session.admin.email,
      name: session.admin.name,
      role: session.admin.role as AdminRole,
    };
    return true;
  }
}
