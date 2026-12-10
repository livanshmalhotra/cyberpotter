// Starts a throwaway PostgreSQL for the end-to-end tests and applies migrations.
import { execSync } from 'node:child_process';
import { rmSync } from 'node:fs';
import { startLocalDb } from '../scripts/local-db.mjs';

export default async function () {
  rmSync('.data/pg-test', { recursive: true, force: true });
  const db = await startLocalDb({ dir: '.data/pg-test', port: 5434, database: 'cyberpotter_test', persistent: false });
  execSync('npx prisma migrate deploy', { env: { ...process.env, DATABASE_URL: db.url }, stdio: 'pipe' });
  process.env.TEST_DATABASE_URL = db.url;
  globalThis.__TEST_DB__ = db;
}
