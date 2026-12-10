// Creates .env for local development with fresh random secrets.
// Never commit .env. Deployed environments get secrets from AWS Secrets Manager.
import { randomBytes } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const key = () => randomBytes(32).toString('base64');

export function ensureEnv(file = '.env') {
  if (!existsSync(file)) {
    const dbPassword = randomBytes(12).toString('hex');
    const template = readFileSync('.env.example', 'utf8')
      .replace('LOCAL_DB_PASSWORD=change-me', `LOCAL_DB_PASSWORD=${dbPassword}`)
      .replace('postgres:change-me@', `postgres:${dbPassword}@`)
      .replace('JWT_SECRET=change-me', `JWT_SECRET=${randomBytes(48).toString('base64url')}`)
      .replace('PHONE_ENC_KEY=change-me', `PHONE_ENC_KEY=${key()}`)
      .replace('PHONE_HASH_KEY=change-me', `PHONE_HASH_KEY=${key()}`)
      .replace('OTP_SECRET=change-me', `OTP_SECRET=${key()}`);
    writeFileSync(file, template);
    console.log('Created .env with new random keys.');
  }
  return Object.fromEntries(
    readFileSync(file, 'utf8')
      .split(/\r?\n/)
      .filter((l) => /^[A-Z_]+=/.test(l))
      .map((l) => [l.slice(0, l.indexOf('=')), l.slice(l.indexOf('=') + 1)]),
  );
}

if (process.argv[1] === fileURLToPath(import.meta.url)) ensureEnv();
