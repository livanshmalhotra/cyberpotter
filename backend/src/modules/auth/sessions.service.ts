import { Inject, Injectable } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { unauthorized, type AccessClaims } from '../../common/auth.guard';
import { Clock } from '../../common/clock';
import { CryptoService } from '../../common/crypto.service';
import { PrismaService } from '../../common/prisma.service';
import { ENV, type Env } from '../../config/env';
import type { TokensDto } from './auth.dto';

/**
 * 15-minute access tokens (JWT) and 30-day refresh tokens. A refresh token is
 * "<sessionId>.<secret>"; only its SHA-256 is stored. It rotates on every
 * use, and presenting an old one signs that device out, since it means the
 * token was copied.
 */
@Injectable()
export class SessionsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly jwt: JwtService,
    private readonly clock: Clock,
    @Inject(ENV) private readonly env: Env,
  ) {}

  private async issue(
    sessionId: string,
    userId: string,
    refreshToken: string,
    expiresAt: Date,
  ): Promise<TokensDto> {
    const claims: AccessClaims = { sub: userId, sid: sessionId, typ: 'access' };
    return {
      accessToken: await this.jwt.signAsync(claims, {
        expiresIn: this.env.accessTokenTtlSec,
      }),
      accessTokenExpiresInSec: this.env.accessTokenTtlSec,
      refreshToken,
      refreshTokenExpiresAt: expiresAt.toISOString(),
    };
  }

  private expiry() {
    return new Date(
      this.clock.now().getTime() + this.env.refreshTokenTtlDays * 86_400_000,
    );
  }

  async start(userId: string, deviceId: string | null): Promise<TokensDto> {
    const id = crypto.randomUUID();
    const token = `${id}.${CryptoService.randomToken()}`;
    const expiresAt = this.expiry();
    if (deviceId) {
      // One live session per device: signing in again replaces the old one.
      await this.prisma.session.updateMany({
        where: { deviceId, revokedAt: null },
        data: { revokedAt: this.clock.now(), revokeReason: 'replaced' },
      });
    }
    await this.prisma.session.create({
      data: {
        id,
        userId,
        deviceId,
        refreshHash: CryptoService.sha256(token),
        expiresAt,
      },
    });
    return this.issue(id, userId, token, expiresAt);
  }

  async refresh(token: string): Promise<TokensDto> {
    const [sessionId] = token.split('.');
    const session = /^[0-9a-f-]{36}$/.test(sessionId ?? '')
      ? await this.prisma.session.findUnique({
          where: { id: sessionId },
          include: { user: true },
        })
      : null;
    if (!session || session.revokedAt || session.user.status !== 'active')
      throw unauthorized();

    const now = this.clock.now();
    const hash = CryptoService.sha256(token);
    if (session.expiresAt <= now)
      throw unauthorized('Your sign-in has expired. Please sign in again.');

    if (
      session.prevRefreshHash &&
      CryptoService.safeEqual(hash, session.prevRefreshHash)
    ) {
      await this.revoke(session.id, 'refresh_reuse');
      throw unauthorized(
        'For your safety we signed this device out. Please sign in again.',
      );
    }
    if (!CryptoService.safeEqual(hash, session.refreshHash))
      throw unauthorized();

    const next = `${session.id}.${CryptoService.randomToken()}`;
    const expiresAt = this.expiry();
    // Conditional on the old hash, so two parallel refreshes can't both win.
    const { count } = await this.prisma.session.updateMany({
      where: { id: session.id, refreshHash: hash, revokedAt: null },
      data: {
        refreshHash: CryptoService.sha256(next),
        prevRefreshHash: hash,
        expiresAt,
        lastUsedAt: now,
      },
    });
    if (count !== 1) {
      await this.revoke(session.id, 'refresh_reuse');
      throw unauthorized(
        'For your safety we signed this device out. Please sign in again.',
      );
    }
    return this.issue(session.id, session.userId, next, expiresAt);
  }

  async revoke(sessionId: string, reason: string) {
    await this.prisma.session.updateMany({
      where: { id: sessionId, revokedAt: null },
      data: { revokedAt: this.clock.now(), revokeReason: reason },
    });
  }
}
