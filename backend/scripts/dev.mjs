// npm run dev: one command for local development.
//   1. Creates .env with fresh random keys the first time.
//   2. Starts a local PostgreSQL (unless DATABASE_URL points somewhere else).
//   3. Applies database migrations.
//   4. Loads the launch content and makes a first staff account (first run only).
//   5. Starts the API with reload on save.
import { spawn, spawnSync } from 'node:child_process';
import { ensureEnv } from './setup.mjs';
import { startLocalDb } from './local-db.mjs';

const env = ensureEnv();
let db = null;
if (env.DATABASE_URL.includes('localhost:5433')) {
  process.stdout.write('Starting local PostgreSQL on port 5433... ');
  db = await startLocalDb({ dir: '.data/pg', port: 5433, password: env.LOCAL_DB_PASSWORD, database: 'cyberpotter' });
  console.log('ready.');
}

const migrate = spawnSync('npx', ['prisma', 'migrate', 'deploy'], { stdio: 'inherit', shell: true });
if (migrate.status !== 0) {
  await db?.stop();
  process.exit(migrate.status ?? 1);
}

spawnSync('npx', ['ts-node', '--transpile-only', 'src/cli.ts', 'bootstrap'], { stdio: 'inherit', shell: true });

const api = spawn('npx', ['nest', 'start', '--watch'], { stdio: 'inherit', shell: true });
let stopping = false;
const stop = async () => {
  if (stopping) return;
  stopping = true;
  api.kill();
  await db?.stop();
  process.exit(0);
};
process.on('SIGINT', stop);
process.on('SIGTERM', stop);
api.on('exit', stop);
