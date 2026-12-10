import { NestFactory } from '@nestjs/core';
import { writeFileSync } from 'node:fs';
import { stringify } from 'yaml';
import { AppModule } from './app.module';
import { loadEnv } from './config/env';
import { openApiDocument } from './setup-app';

/**
 * Writes openapi.yaml without connecting to anything (Nest preview mode).
 * The app's Dart client and the admin panel's TypeScript client are generated
 * from this file.
 */
async function main() {
  const key = Buffer.alloc(32).toString('base64');
  const env = loadEnv({
    NODE_ENV: 'development',
    DATABASE_URL: 'postgresql://unused',
    JWT_SECRET: 'x'.repeat(32),
    PHONE_ENC_KEY: key,
    PHONE_HASH_KEY: key,
    OTP_SECRET: key,
  });
  const app = await NestFactory.create(AppModule.register(env), {
    preview: true,
    logger: false,
  });
  writeFileSync('openapi.yaml', stringify(openApiDocument(app)));
  await app.close();
  console.log('Wrote openapi.yaml');
}

void main();
