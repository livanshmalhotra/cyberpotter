import type { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { randomBytes } from 'node:crypto';
import request from 'supertest';
import type { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { Clock } from '../src/common/clock';
import { KvStore, MemoryKvStore } from '../src/common/kv.store';
import { loadEnv } from '../src/config/env';
import { ConsoleSmsSender, SmsSender } from '../src/modules/sms/sms.service';
import { configureApp } from '../src/setup-app';

export class FakeClock extends Clock {
  private t = Date.parse('2026-12-03T10:00:00Z');
  now() {
    return new Date(this.t);
  }
  advance(seconds: number) {
    this.t += seconds * 1000;
  }
}

export interface TestApp {
  app: INestApplication<App>;
  http: () => ReturnType<typeof request>;
  clock: FakeClock;
  sms: ConsoleSmsSender;
  close: () => Promise<void>;
}

/** A fresh API (own clock, SMS outbox and in-memory Redis) on the shared test database. */
export async function makeApp(
  extraEnv: Record<string, string> = {},
): Promise<TestApp> {
  const key = () => randomBytes(32).toString('base64');
  const env = loadEnv({
    NODE_ENV: 'test',
    DATABASE_URL: process.env.TEST_DATABASE_URL!,
    JWT_SECRET: randomBytes(32).toString('hex'),
    PHONE_ENC_KEY: Buffer.alloc(32, 3).toString('base64'),
    PHONE_HASH_KEY: Buffer.alloc(32, 7).toString('base64'), // stable, so numbers match across apps
    OTP_SECRET: key(),
    OTP_DEV_ECHO: 'true',
    ...extraEnv,
  });
  const clock = new FakeClock();
  const sms = new ConsoleSmsSender();
  (sms as unknown as { log: { log: () => void } }).log = { log: () => {} };
  const moduleRef = await Test.createTestingModule({
    imports: [AppModule.register(env)],
  })
    .overrideProvider(Clock)
    .useValue(clock)
    .overrideProvider(SmsSender)
    .useValue(sms)
    .overrideProvider(KvStore)
    .useValue(new MemoryKvStore(() => clock.now().getTime()))
    .compile();
  const app = configureApp(
    moduleRef.createNestApplication({ logger: false }),
    env,
  ) as INestApplication<App>;
  await app.init();
  return {
    app,
    http: () => request(app.getHttpServer()),
    clock,
    sms,
    close: () => app.close(),
  };
}

let counter = 0;
/** A unique, valid Indian mobile number per call. */
export function newPhone(): string {
  counter += 1;
  return `9${String(Date.now() % 1e5).padStart(5, '0')}${String(counter).padStart(4, '0')}`;
}

/** Registers and signs in; returns tokens and the profile. */
export async function signIn(
  t: TestApp,
  phone = newPhone(),
  name = 'Priya Sharma',
) {
  const req = await t
    .http()
    .post('/v1/auth/otp/request')
    .send({ phone })
    .expect(200);
  const res = await t
    .http()
    .post('/v1/auth/otp/verify')
    .send({ phone, code: req.body.devCode, name })
    .expect(200);
  return { phone, ...res.body } as {
    phone: string;
    accessToken: string;
    refreshToken: string;
    isNewUser: boolean;
    user: Record<string, unknown>;
  };
}
