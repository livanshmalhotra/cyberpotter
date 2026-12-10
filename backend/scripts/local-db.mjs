// A real PostgreSQL 16 for local development and tests, with no install,
// password or Docker needed. Data lives in .data/ (git-ignored).
import EmbeddedPostgres from 'embedded-postgres';
import { existsSync } from 'node:fs';
import path from 'node:path';

/**
 * Starts PostgreSQL in `dir` on `port` and makes sure `database` exists.
 * Returns a stop() function.
 */
export async function startLocalDb({ dir, port, user = 'postgres', password = 'postgres', database, persistent = true, quiet = true }) {
  const pg = new EmbeddedPostgres({
    databaseDir: path.resolve(dir),
    user,
    password,
    port,
    persistent,
    // UTF-8 always: on Windows initdb otherwise picks WIN1252, which can't
    // store Indian-script names or emoji.
    initdbFlags: ['--encoding=UTF8', '--locale=C'],
    onLog: quiet ? () => {} : console.log,
    onError: (e) => {
      const text = String(e);
      if (!quiet || /FATAL|PANIC/.test(text)) console.error(text);
    },
  });
  if (!existsSync(path.join(path.resolve(dir), 'PG_VERSION'))) await pg.initialise();
  try {
    await pg.start();
  } catch {
    // After an unclean stop PostgreSQL first recovers, and the helper can give
    // up before it's ready. Wait for it to accept connections instead.
  }
  const client = await connectWithRetry(pg, 30);
  const { rowCount } = await client.query('SELECT 1 FROM pg_database WHERE datname = $1', [database]);
  await client.end();
  if (!rowCount) await pg.createDatabase(database);
  return {
    url: `postgresql://${user}:${password}@localhost:${port}/${database}`,
    stop: () => pg.stop(),
  };
}

async function connectWithRetry(pg, seconds) {
  for (let i = 0; ; i++) {
    const client = pg.getPgClient();
    try {
      await client.connect();
      return client;
    } catch (e) {
      await client.end().catch(() => {});
      if (i >= seconds) throw new Error(`Local PostgreSQL did not start: ${e.message}`);
      await new Promise((r) => setTimeout(r, 1000));
    }
  }
}
