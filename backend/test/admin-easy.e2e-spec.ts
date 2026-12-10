import { PrismaService } from '../src/common/prisma.service';
import { hashPassword } from '../src/common/password';
import { loadEnv } from '../src/config/env';
import { makeApp, type TestApp } from './helpers';

/** ADMIN_EASY_LOGIN (development only): email and password are enough. */
let t: TestApp;
beforeEach(async () => {
  t = await makeApp({ ADMIN_EASY_LOGIN: 'true' });
});
afterEach(() => t.close());

const bearer = (token: string) => ({ Authorization: `Bearer ${token}` });

async function staff(mustChangePassword = true) {
  const email = `easy-${Date.now()}-${Math.random().toString(16).slice(2, 8)}@example.org`;
  await t.app.get(PrismaService).admin.create({
    data: {
      email,
      name: 'Easy',
      role: 'super',
      passwordHash: await hashPassword('temp1234'),
      mustChangePassword,
    },
  });
  return email;
}

it('signs in with just email and password, no code or password change', async () => {
  const email = await staff();
  const res = await t
    .http()
    .post('/v1/admin/auth/login')
    .send({ email, password: 'temp1234' })
    .expect(200);
  expect(res.body.token).toMatch(/^cpa_/);
  expect(res.body.next).toBeUndefined();
  const meta = await t
    .http()
    .get('/v1/admin/meta')
    .set(bearer(res.body.token))
    .expect(200);
  expect(meta.body.easyLogin).toBe(true);
});

it('still rejects a wrong password', async () => {
  const email = await staff();
  const res = await t
    .http()
    .post('/v1/admin/auth/login')
    .send({ email, password: 'nope' })
    .expect(401);
  expect(res.body.error.code).toBe('BAD_LOGIN');
});

it('allows short passwords and a chosen password for new staff', async () => {
  const email = await staff(false);
  const { body } = await t
    .http()
    .post('/v1/admin/auth/login')
    .send({ email, password: 'temp1234' })
    .expect(200);
  await t
    .http()
    .post('/v1/admin/me/password')
    .set(bearer(body.token))
    .send({ currentPassword: 'temp1234', newPassword: 'abcd' })
    .expect(204);
  const made = await t
    .http()
    .post('/v1/admin/admins')
    .set(bearer(body.token))
    .send({
      email: `new-${email}`,
      name: 'New person',
      role: 'content',
      password: 'pass',
    })
    .expect(201);
  expect(made.body.temporaryPassword).toBe('pass');
  await t
    .http()
    .post('/v1/admin/auth/login')
    .send({ email: `new-${email}`, password: 'pass' })
    .expect(200);
  await t
    .http()
    .post('/v1/admin/admins')
    .set(bearer(body.token))
    .send({
      email: `x-${email}`,
      name: 'Too short',
      role: 'content',
      password: 'abc',
    })
    .expect(400);
});

it('cannot be turned on in production', () => {
  expect(() =>
    loadEnv({
      NODE_ENV: 'production',
      DATABASE_URL: 'postgresql://x',
      REDIS_URL: 'redis://x',
      JWT_SECRET: 'x'.repeat(40),
      PHONE_ENC_KEY: Buffer.alloc(32).toString('base64'),
      PHONE_HASH_KEY: Buffer.alloc(32).toString('base64'),
      OTP_SECRET: Buffer.alloc(32).toString('base64'),
      SMS_PROVIDER: 'msg91',
      MSG91_AUTH_KEY: 'k',
      MSG91_OTP_TEMPLATE_ID: 't',
      ADMIN_EASY_LOGIN: 'true',
    }),
  ).toThrow(/ADMIN_EASY_LOGIN/);
});
