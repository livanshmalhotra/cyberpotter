import { CryptoService } from './common/crypto.service';
import { MemoryKvStore } from './common/kv.store';
import { maskPhone, nameError, normalizeIndianMobile } from './common/phone';
import { loadEnv, type Env } from './config/env';
import {
  cityFrom,
  DemoPlacesProvider,
} from './modules/institutes/places.provider';

// These mirror the Flutter app's tests (test/registration_test.dart), so the
// app and the server accept and reject the same input.

describe('name rules', () => {
  it('accepts names in Indian scripts and common punctuation', () => {
    expect(nameError('Priya Sharma')).toBeNull();
    expect(nameError("  D'Souza   Anil  ")).toBeNull();
    expect(nameError('प्रिया शर्मा')).toBeNull();
    expect(nameError('R. K. Iyer-Menon')).toBeNull();
  });

  it('rejects empty, too short or non-letter names', () => {
    expect(nameError('   ')).toBe('Enter your name.');
    expect(nameError('P')).toContain('at least 2');
    expect(nameError('12345')).toContain('letters');
    expect(nameError('Priya_99')).toContain('letters');
    expect(nameError('a'.repeat(51))).toContain('under 50');
  });
});

describe('phone rules', () => {
  it('normalises Indian mobiles', () => {
    expect(normalizeIndianMobile('98765 43210')).toBe('9876543210');
    expect(normalizeIndianMobile('+91-98765-43210')).toBe('9876543210');
    expect(normalizeIndianMobile('919876543210')).toBe('9876543210');
    expect(normalizeIndianMobile('09876543210')).toBe('9876543210');
    expect(normalizeIndianMobile('5876543210')).toBeNull();
    expect(normalizeIndianMobile('98765')).toBeNull();
  });

  it('masks like the app', () => {
    expect(maskPhone('9876543210')).toBe('+91 98••• ••210');
  });
});

describe('institute suggestions (demo stand-in for Google Places)', () => {
  it('needs 3 letters and stays inside the category', () => {
    expect(DemoPlacesProvider.search('dp', 'school')).toEqual([]);
    const dps = DemoPlacesProvider.search('dps', 'school');
    expect(dps).toHaveLength(3);
    expect(dps.every((s) => s.name.startsWith('Delhi Public School'))).toBe(
      true,
    );
    expect(DemoPlacesProvider.search('dps', 'college')).toEqual([]);
  });

  it('tolerates typos and matches city names', () => {
    expect(DemoPlacesProvider.search('jadavpr', 'college')[0].name).toBe(
      'Jadavpur University',
    );
    const kv = DemoPlacesProvider.search('kendriya mumbai', 'school');
    expect(kv).toHaveLength(1);
    expect(kv[0].name).toContain('Powai');
  });

  it('reads the locality from Google secondary text', () => {
    expect(cityFrom('Sector 12, R.K. Puram, New Delhi, Delhi, India')).toBe(
      'R.K. Puram, New Delhi',
    );
    expect(cityFrom('Kota, Rajasthan, India')).toBe('Kota');
    expect(cityFrom(undefined)).toBeNull();
  });
});

describe('phone encryption', () => {
  const key = Buffer.alloc(32, 1).toString('base64');
  const env = {
    phoneEncKey: Buffer.alloc(32, 1),
    phoneHashKey: Buffer.alloc(32, 2),
    otpSecret: Buffer.alloc(32, 3),
  } as Env;
  const crypto = new CryptoService(env);

  it('round-trips and never repeats ciphertext', () => {
    const a = crypto.encrypt('9876543210');
    expect(a).not.toContain('9876543210');
    expect(crypto.decrypt(a)).toBe('9876543210');
    expect(crypto.encrypt('9876543210')).not.toBe(a);
    expect(key).toBeTruthy();
  });

  it('hashes the same number the same way, for lookup', () => {
    expect(crypto.phoneHash('9876543210')).toBe(crypto.phoneHash('9876543210'));
    expect(crypto.phoneHash('9876543210')).not.toBe(
      crypto.phoneHash('9876543211'),
    );
  });
});

describe('settings checks', () => {
  const base = {
    DATABASE_URL: 'postgresql://x',
    JWT_SECRET: 'x'.repeat(32),
    PHONE_ENC_KEY: Buffer.alloc(32).toString('base64'),
    PHONE_HASH_KEY: Buffer.alloc(32).toString('base64'),
    OTP_SECRET: Buffer.alloc(32).toString('base64'),
  };

  it('refuses demo-only options in production', () => {
    const prod = {
      ...base,
      NODE_ENV: 'production',
      REDIS_URL: 'redis://r',
      SMS_PROVIDER: 'msg91',
      MSG91_AUTH_KEY: 'k',
      MSG91_OTP_TEMPLATE_ID: 't',
    };
    expect(() => loadEnv(prod)).not.toThrow();
    expect(() => loadEnv({ ...prod, OTP_DEV_ECHO: 'true' })).toThrow(
      'OTP_DEV_ECHO',
    );
    expect(() => loadEnv({ ...prod, SMS_PROVIDER: 'console' })).toThrow(
      'msg91',
    );
    expect(() => loadEnv({ ...prod, REDIS_URL: '' })).toThrow('REDIS_URL');
  });

  it('needs real secrets', () => {
    expect(() => loadEnv({ ...base, JWT_SECRET: 'short' })).toThrow(
      '32 characters',
    );
    expect(() => loadEnv({ ...base, PHONE_ENC_KEY: 'abc' })).toThrow(
      '32 bytes',
    );
  });
});

describe('memory store', () => {
  it('expires keys and counts within a window', async () => {
    let now = 0;
    const kv = new MemoryKvStore(() => now);
    expect(await kv.incr('c', 10)).toBe(1);
    expect(await kv.incr('c', 10)).toBe(2);
    now = 11_000;
    expect(await kv.incr('c', 10)).toBe(1);
    await kv.set('k', 'v', 5);
    now += 6_000;
    expect(await kv.get('k')).toBeNull();
  });
});
