import { hashPassword, passwordProblem, verifyPassword } from './password';
import { base32Encode, totpCode, totpStep, verifyTotp } from './totp';

describe('authenticator codes (RFC 6238 test values)', () => {
  const secret = base32Encode(Buffer.from('12345678901234567890'));

  it.each([
    [59, '287082'],
    [1111111109, '081804'],
    [1234567890, '005924'],
    [2000000000, '279037'],
  ])('at %i s the code is %s', (sec, code) => {
    expect(totpCode(secret, totpStep(sec * 1000))).toBe(code);
  });

  it('accepts one step of clock drift and refuses replays', () => {
    const now = 1234567890_000;
    const prev = totpCode(secret, totpStep(now) - 1);
    const step = verifyTotp(secret, prev, now, null);
    expect(step).toBe(totpStep(now) - 1);
    expect(verifyTotp(secret, prev, now, step)).toBeNull();
    expect(verifyTotp(secret, '000000', now, null)).toBeNull();
    expect(verifyTotp(secret, 'abc', now, null)).toBeNull();
  });
});

describe('staff passwords', () => {
  it('hashes and checks', async () => {
    const h = await hashPassword('Monsoon-Kettle-42!');
    expect(h).toMatch(/^s1:/);
    await expect(verifyPassword('Monsoon-Kettle-42!', h)).resolves.toBe(true);
    await expect(verifyPassword('monsoon-kettle-42!', h)).resolves.toBe(false);
  });

  it('explains weak passwords', () => {
    expect(passwordProblem('short', 'a@b.in')).toMatch(/12 characters/);
    expect(passwordProblem('aaaaaaaaaaaaaaa', 'a@b.in')).toMatch(/repetitive/);
    expect(passwordProblem('priya-is-great-2026', 'priya@cp.in')).toMatch(
      /email/,
    );
    expect(passwordProblem('Monsoon-Kettle-42!', 'priya@cp.in')).toBeNull();
  });
});
