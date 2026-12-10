import { Inject, Injectable } from '@nestjs/common';
import {
  createCipheriv,
  createDecipheriv,
  createHash,
  createHmac,
  randomBytes,
  timingSafeEqual,
} from 'node:crypto';
import { ENV, type Env } from '../config/env';

/**
 * Phone encryption and hashing. In AWS the keys come from Secrets Manager,
 * wrapped by KMS; locally they come from .env.
 */
@Injectable()
export class CryptoService {
  constructor(@Inject(ENV) private readonly env: Env) {}

  /** AES-256-GCM. Output: base64(iv | tag | ciphertext), prefixed with a key version. */
  encrypt(plain: string): string {
    const iv = randomBytes(12);
    const cipher = createCipheriv('aes-256-gcm', this.env.phoneEncKey, iv);
    const ct = Buffer.concat([cipher.update(plain, 'utf8'), cipher.final()]);
    return (
      'v1:' + Buffer.concat([iv, cipher.getAuthTag(), ct]).toString('base64')
    );
  }

  decrypt(stored: string): string {
    const [version, data] = stored.split(':');
    if (version !== 'v1' || !data)
      throw new Error('Unknown ciphertext version');
    const buf = Buffer.from(data, 'base64');
    const decipher = createDecipheriv(
      'aes-256-gcm',
      this.env.phoneEncKey,
      buf.subarray(0, 12),
    );
    decipher.setAuthTag(buf.subarray(12, 28));
    return Buffer.concat([
      decipher.update(buf.subarray(28)),
      decipher.final(),
    ]).toString('utf8');
  }

  /** Keyed hash, so a leaked table can't be reversed by hashing every number. */
  phoneHash(phone: string): string {
    return createHmac('sha256', this.env.phoneHashKey)
      .update(phone)
      .digest('base64url');
  }

  codeHash(scope: string, code: string): string {
    return createHmac('sha256', this.env.otpSecret)
      .update(`${scope}:${code}`)
      .digest('base64url');
  }

  static sha256(value: string): string {
    return createHash('sha256').update(value).digest('base64url');
  }

  static randomToken(bytes = 32): string {
    return randomBytes(bytes).toString('base64url');
  }

  static safeEqual(a: string, b: string): boolean {
    const x = Buffer.from(a);
    const y = Buffer.from(b);
    return x.length === y.length && timingSafeEqual(x, y);
  }
}
