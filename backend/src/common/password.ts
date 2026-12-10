import { randomBytes, scrypt, timingSafeEqual } from 'node:crypto';

/**
 * Staff passwords. scrypt from Node's standard library, stored as
 * "s1:<salt>:<hash>" (base64url) so the parameters can change later.
 */
const KEYLEN = 32;
const OPTS = { N: 16384, r: 8, p: 1, maxmem: 64 * 1024 * 1024 };

function derive(password: string, salt: Buffer): Promise<Buffer> {
  return new Promise((resolve, reject) =>
    scrypt(password.normalize('NFKC'), salt, KEYLEN, OPTS, (err, key) =>
      err ? reject(err) : resolve(key),
    ),
  );
}

export async function hashPassword(password: string): Promise<string> {
  const salt = randomBytes(16);
  const key = await derive(password, salt);
  return `s1:${salt.toString('base64url')}:${key.toString('base64url')}`;
}

/** A hash of a random password, so unknown emails take as long as known ones. */
export const DUMMY_HASH =
  's1:AAAAAAAAAAAAAAAAAAAAAA:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';

export async function verifyPassword(
  password: string,
  stored: string,
): Promise<boolean> {
  const [version, salt, hash] = stored.split(':');
  if (version !== 's1' || !salt || !hash) return false;
  const expected = Buffer.from(hash, 'base64url');
  const actual = await derive(password, Buffer.from(salt, 'base64url'));
  return expected.length === actual.length && timingSafeEqual(expected, actual);
}

/** Rules for a staff password. Returns a plain-language problem, or null. */
export function passwordProblem(
  password: string,
  email: string,
): string | null {
  if (password.length < 12) return 'Use at least 12 characters.';
  if (password.length > 200) return 'Use at most 200 characters.';
  if (new Set(password).size < 6) return 'Use a less repetitive password.';
  const local = email.split('@')[0]?.toLowerCase() ?? '';
  if (local.length >= 4 && password.toLowerCase().includes(local))
    return "Don't include your email name in the password.";
  if (/^(password|cyberpotter|qwerty|123456)/i.test(password))
    return 'That password is too easy to guess.';
  return null;
}

/** Development only (ADMIN_EASY_LOGIN): any password of 4 or more characters. */
export function easyPasswordProblem(password: string): string | null {
  if (password.length < 4) return 'Use at least 4 characters.';
  if (password.length > 200) return 'Use at most 200 characters.';
  return null;
}

/** A temporary password for a new or reset staff account: 4 groups of 4. */
export function temporaryPassword(): string {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';
  const bytes = randomBytes(16);
  let out = '';
  for (let i = 0; i < 16; i++) {
    if (i && i % 4 === 0) out += '-';
    out += alphabet[bytes[i] % alphabet.length];
  }
  return out;
}
