/**
 * Reads and checks environment settings once at start-up. The server refuses
 * to start with missing secrets or with demo-only options in production.
 */
export interface Env {
  nodeEnv: 'development' | 'test' | 'production';
  port: number;
  databaseUrl: string;
  /** Empty means an in-memory store (development and tests only). */
  redisUrl: string | null;
  trustProxy: number;
  corsOrigins: string[];

  jwtSecret: string;
  accessTokenTtlSec: number;
  refreshTokenTtlDays: number;
  /** 32-byte key for AES-256-GCM phone encryption (KMS-wrapped in AWS). */
  phoneEncKey: Buffer;
  phoneHashKey: Buffer;
  otpSecret: Buffer;

  smsProvider: 'console' | 'msg91';
  msg91AuthKey: string | null;
  msg91OtpTemplateId: string | null;
  msg91GuardianTemplateId: string | null;
  /** Staging: only these numbers get a real SMS (empty = everyone). */
  smsAllowList: string[];
  /** Development only: return the OTP in the API response so the demo app can show it. */
  otpDevEcho: boolean;

  googlePlacesApiKey: string | null;
  privacyNoticeVersion: string;
  /** Built web admin panel to serve at /admin (default: ../admin/dist). */
  adminWebDir: string | null;
  /**
   * Development only: staff sign in with just email and password (no
   * authenticator code, no forced password change, short passwords allowed).
   */
  adminEasyLogin: boolean;
}

function required(name: string, source: NodeJS.ProcessEnv): string {
  const v = source[name]?.trim();
  if (!v)
    throw new Error(
      `Missing setting ${name}. Copy .env.example to .env (or run npm run setup).`,
    );
  return v;
}

function key(name: string, source: NodeJS.ProcessEnv): Buffer {
  const buf = Buffer.from(required(name, source), 'base64');
  if (buf.length !== 32)
    throw new Error(`${name} must be 32 bytes, base64-encoded.`);
  return buf;
}

function list(v: string | undefined): string[] {
  return (v ?? '')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
}

export function loadEnv(source: NodeJS.ProcessEnv = process.env): Env {
  const nodeEnv = (source.NODE_ENV ?? 'development') as Env['nodeEnv'];
  if (!['development', 'test', 'production'].includes(nodeEnv)) {
    throw new Error('NODE_ENV must be development, test or production.');
  }
  const prod = nodeEnv === 'production';

  const jwtSecret = required('JWT_SECRET', source);
  if (jwtSecret.length < 32)
    throw new Error('JWT_SECRET must be at least 32 characters.');

  const smsProvider = (source.SMS_PROVIDER ?? 'console') as Env['smsProvider'];
  if (!['console', 'msg91'].includes(smsProvider))
    throw new Error('SMS_PROVIDER must be console or msg91.');

  const env: Env = {
    nodeEnv,
    port: Number(source.PORT ?? 3000),
    databaseUrl: required('DATABASE_URL', source),
    redisUrl: source.REDIS_URL?.trim() || null,
    trustProxy: Number(source.TRUST_PROXY ?? 0),
    corsOrigins: list(source.CORS_ORIGINS),
    jwtSecret,
    accessTokenTtlSec: Number(source.ACCESS_TOKEN_TTL_SEC ?? 15 * 60),
    refreshTokenTtlDays: Number(source.REFRESH_TOKEN_TTL_DAYS ?? 30),
    phoneEncKey: key('PHONE_ENC_KEY', source),
    phoneHashKey: key('PHONE_HASH_KEY', source),
    otpSecret: key('OTP_SECRET', source),
    smsProvider,
    msg91AuthKey: source.MSG91_AUTH_KEY?.trim() || null,
    msg91OtpTemplateId: source.MSG91_OTP_TEMPLATE_ID?.trim() || null,
    msg91GuardianTemplateId: source.MSG91_GUARDIAN_TEMPLATE_ID?.trim() || null,
    smsAllowList: list(source.SMS_ALLOW_LIST),
    otpDevEcho: source.OTP_DEV_ECHO === 'true',
    googlePlacesApiKey: source.GOOGLE_PLACES_API_KEY?.trim() || null,
    privacyNoticeVersion: source.PRIVACY_NOTICE_VERSION ?? '2026-12',
    adminWebDir: source.ADMIN_WEB_DIR?.trim() || null,
    adminEasyLogin: source.ADMIN_EASY_LOGIN === 'true',
  };

  if (
    smsProvider === 'msg91' &&
    (!env.msg91AuthKey || !env.msg91OtpTemplateId)
  ) {
    throw new Error(
      'SMS_PROVIDER=msg91 needs MSG91_AUTH_KEY and MSG91_OTP_TEMPLATE_ID.',
    );
  }
  if (prod) {
    if (env.otpDevEcho)
      throw new Error('OTP_DEV_ECHO cannot be on in production.');
    if (env.adminEasyLogin)
      throw new Error(
        'ADMIN_EASY_LOGIN cannot be on in production: staff need 2-step verification there.',
      );
    if (smsProvider === 'console')
      throw new Error('Production needs SMS_PROVIDER=msg91.');
    if (!env.redisUrl) throw new Error('Production needs REDIS_URL.');
  }
  return env;
}

export const ENV = Symbol('ENV');
