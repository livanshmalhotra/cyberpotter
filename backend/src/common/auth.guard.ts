import {
  CanActivate,
  createParamDecorator,
  ExecutionContext,
  HttpStatus,
  Injectable,
  SetMetadata,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { JwtService } from '@nestjs/jwt';
import type { Request } from 'express';
import { ApiError } from './errors';
import { PrismaService } from './prisma.service';

export interface AuthUser {
  userId: string;
  sessionId: string;
}

export interface AccessClaims {
  sub: string;
  sid: string;
  typ: 'access';
}

type AuthedRequest = Request & { auth?: AuthUser };

const OPTIONAL_AUTH = 'optionalAuth';
/** Signed-in users are recognised, but guests are let through too. */
export const OptionalAuth = () => SetMetadata(OPTIONAL_AUTH, true);

export const CurrentUser = createParamDecorator(
  (_: unknown, ctx: ExecutionContext) =>
    ctx.switchToHttp().getRequest<AuthedRequest>().auth,
);

export const unauthorized = (message = 'Please sign in again.') =>
  new ApiError(HttpStatus.UNAUTHORIZED, 'UNAUTHORIZED', message);

/**
 * Checks the 15-minute access token, then the session row, so a sign-out or
 * account deletion takes effect at once rather than when the token expires.
 */
@Injectable()
export class AuthGuard implements CanActivate {
  constructor(
    private readonly jwt: JwtService,
    private readonly prisma: PrismaService,
    private readonly reflector: Reflector,
  ) {}

  async canActivate(ctx: ExecutionContext): Promise<boolean> {
    const optional = this.reflector.getAllAndOverride<boolean>(OPTIONAL_AUTH, [
      ctx.getHandler(),
      ctx.getClass(),
    ]);
    const req = ctx.switchToHttp().getRequest<AuthedRequest>();
    const header = req.headers.authorization;
    if (!header?.startsWith('Bearer ')) {
      if (optional) return true;
      throw unauthorized('Please sign in to continue.');
    }

    let claims: AccessClaims;
    try {
      claims = await this.jwt.verifyAsync<AccessClaims>(header.slice(7));
    } catch {
      throw unauthorized('Your sign-in has expired. Please refresh it.');
    }
    if (claims.typ !== 'access') throw unauthorized();

    const session = await this.prisma.session.findUnique({
      where: { id: claims.sid },
      select: {
        revokedAt: true,
        userId: true,
        user: { select: { status: true } },
      },
    });
    if (
      !session ||
      session.revokedAt ||
      session.userId !== claims.sub ||
      session.user.status !== 'active'
    ) {
      throw unauthorized();
    }
    req.auth = { userId: claims.sub, sessionId: claims.sid };
    return true;
  }
}
