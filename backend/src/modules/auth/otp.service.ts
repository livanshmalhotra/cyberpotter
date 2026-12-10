import { HttpStatus, Injectable } from '@nestjs/common';
import { randomInt } from 'node:crypto';
import { Clock } from '../../common/clock';
import { CryptoService } from '../../common/crypto.service';
import { ApiError, tooMany } from '../../common/errors';
import { KvStore } from '../../common/kv.store';
import { RateLimiter } from '../../common/rate-limiter';

export type OtpScope = 'login' | 'guardian';

interface Challenge {
  codeHash: string;
  sentAt: number;
  expiresAt: number;
}

export const OTP_RULES = {
  codeLength: 6,
  validitySec: 5 * 60,
  resendCooldownSec: 30,
  maxAttempts: 5,
  maxSendsPerWindow: 4,
  sendWindowSec: 15 * 60,
  maxSendsPerIp: 20,
  maxVerifiesPerIp: 60,
} as const;

const otpError = (code: string, message: string) =>
  new ApiError(HttpStatus.BAD_REQUEST, code, message);

/**
 * One-time codes, with the same rules and wording as the app's demo
 * AuthService: 6 digits, 5 minutes, 30 s between sends, 5 tries, 4 sends per
 * 15 minutes per number, plus a per-IP limit. Only a keyed hash of the code
 * is stored, in Redis, and it is deleted once used.
 */
@Injectable()
export class OtpService {
  constructor(
    private readonly kv: KvStore,
    private readonly crypto: CryptoService,
    private readonly clock: Clock,
    private readonly limiter: RateLimiter,
  ) {}

  private key(scope: OtpScope, subject: string) {
    return `otp:${scope}:${subject}`;
  }

  /** Returns the new code; the caller sends it by SMS. A new code replaces the old one. */
  async issue(
    scope: OtpScope,
    subject: string,
    ip: string,
  ): Promise<{ code: string; expiresInSec: number }> {
    const key = this.key(scope, subject);
    const now = this.clock.now().getTime();
    const existing = await this.kv.getJson<Challenge>(key);
    if (existing) {
      const waitMs = existing.sentAt + OTP_RULES.resendCooldownSec * 1000 - now;
      if (waitMs > 0) {
        const wait = Math.ceil(waitMs / 1000);
        throw tooMany(
          `Please wait ${wait} seconds before asking for a new code.`,
          wait,
        );
      }
    }

    await this.limiter.hit(
      {
        key: `${scope}:ip:${ip}`,
        max: OTP_RULES.maxSendsPerIp,
        windowSec: OTP_RULES.sendWindowSec,
        message:
          'Too many codes were asked for from this network. Please wait 15 minutes and try again.',
      },
      {
        key: `${scope}:sends:${subject}`,
        max: OTP_RULES.maxSendsPerWindow,
        windowSec: OTP_RULES.sendWindowSec,
        message:
          "You've asked for a lot of codes. Please wait 15 minutes and try again.",
      },
    );

    const code = String(randomInt(0, 10 ** OTP_RULES.codeLength)).padStart(
      OTP_RULES.codeLength,
      '0',
    );
    const challenge: Challenge = {
      codeHash: this.crypto.codeHash(`${scope}:${subject}`, code),
      sentAt: now,
      expiresAt: now + OTP_RULES.validitySec * 1000,
    };
    await this.kv.setJson(key, challenge, OTP_RULES.validitySec + 60);
    await this.kv.del(`${key}:tries`);
    await this.kv.del(`${key}:used`);
    return { code, expiresInSec: OTP_RULES.validitySec };
  }

  /** Forgets the current code, e.g. when the SMS could not be sent. */
  async cancel(scope: OtpScope, subject: string) {
    await this.kv.del(this.key(scope, subject));
  }

  async resendInSec(scope: OtpScope, subject: string): Promise<number> {
    const c = await this.kv.getJson<Challenge>(this.key(scope, subject));
    if (!c) return 0;
    return Math.max(
      0,
      Math.ceil(
        (c.sentAt +
          OTP_RULES.resendCooldownSec * 1000 -
          this.clock.now().getTime()) /
          1000,
      ),
    );
  }

  /** Throws a plain-language error unless the code is right. A code works once. */
  async verify(
    scope: OtpScope,
    subject: string,
    input: string,
    ip: string,
  ): Promise<void> {
    await this.limiter.hit({
      key: `${scope}:verify-ip:${ip}`,
      max: OTP_RULES.maxVerifiesPerIp,
      windowSec: OTP_RULES.sendWindowSec,
      message:
        'Too many tries from this network. Please wait 15 minutes and try again.',
    });

    const key = this.key(scope, subject);
    const c = await this.kv.getJson<Challenge>(key);
    if (!c) throw otpError('OTP_NOT_REQUESTED', 'Ask for a code first.');
    if (this.clock.now().getTime() > c.expiresAt) {
      throw otpError(
        'OTP_EXPIRED',
        'That code has expired. Tap "Resend code" to get a new one.',
      );
    }

    const code = input.replace(/\D/g, '');
    if (code.length !== OTP_RULES.codeLength)
      throw otpError('OTP_FORMAT', 'Enter all 6 digits of the code.');

    // Counted atomically before comparing, so parallel guesses can't get extra tries.
    const tries = await this.kv.incr(
      `${key}:tries`,
      OTP_RULES.validitySec + 60,
    );
    if (tries > OTP_RULES.maxAttempts)
      throw otpError('OTP_LOCKED', 'Too many wrong tries. Ask for a new code.');

    if (
      !CryptoService.safeEqual(
        this.crypto.codeHash(`${scope}:${subject}`, code),
        c.codeHash,
      )
    ) {
      const left = OTP_RULES.maxAttempts - tries;
      if (left <= 0)
        throw otpError(
          'OTP_LOCKED',
          'Too many wrong tries. Ask for a new code.',
        );
      throw otpError(
        'OTP_MISMATCH',
        `That code doesn't match. Check it and try again (${left} ${left === 1 ? 'try' : 'tries'} left).`,
      );
    }

    // Single use, even if two requests with the right code arrive together.
    if ((await this.kv.incr(`${key}:used`, OTP_RULES.validitySec + 60)) > 1) {
      throw otpError('OTP_NOT_REQUESTED', 'Ask for a code first.');
    }
    await this.kv.del(key);
    await this.kv.del(`${key}:tries`);
  }
}
