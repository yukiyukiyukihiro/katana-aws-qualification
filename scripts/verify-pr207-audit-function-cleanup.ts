import { spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { dataMigrations } from './data-migrations.ts';
import { seedExistingProgress, verifyBeforeCleanup } from './verify-pr207-audit-fixtures.ts';

const root = resolve(fileURLToPath(new URL('..', import.meta.url)));
const compose = ['compose', '-f', 'test/data/compose.yml'];
const env: NodeJS.ProcessEnv = {
  ...process.env,
  COMPOSE_PROJECT_NAME: process.env.COMPOSE_PROJECT_NAME ?? `kaq-pr207-audit-${process.pid}`,
  KAQ_DATA_AUTH_PORT: process.env.KAQ_DATA_AUTH_PORT ?? String(54800 + (process.pid % 100)),
  KAQ_DATA_REST_PORT: process.env.KAQ_DATA_REST_PORT ?? String(54900 + (process.pid % 100)),
};
process.env.KAQ_DATA_AUTH_PORT = env.KAQ_DATA_AUTH_PORT;
process.env.KAQ_DATA_REST_PORT = env.KAQ_DATA_REST_PORT;
const { createSession, waitForRest } = await import('../test/data/rest-client.ts');
const cleanup = '202612070003_fundamentals_progress_shadow_audit_cleanup.sql';
const sessionId = 'b2070000-0000-4000-8000-000000000001';

function run(command: string, args: string[], input?: string) {
  const result = spawnSync(command, args, {
    cwd: root,
    env,
    input,
    stdio: input === undefined ? 'inherit' : ['pipe', 'inherit', 'inherit'],
  });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(`${command} failed with status ${result.status}`);
}

function psql(input: string) {
  run(
    'docker',
    [
      ...compose,
      'exec',
      '-T',
      'database',
      'psql',
      '-v',
      'ON_ERROR_STOP=1',
      '-U',
      'supabase_auth_admin',
      '-d',
      'kaq_data',
      '-f',
      '-',
    ],
    input,
  );
}

function applyMigration(name: string) {
  run('docker', [
    ...compose,
    'exec',
    '-T',
    'database',
    'psql',
    '-v',
    'ON_ERROR_STOP=1',
    '-U',
    'supabase_auth_admin',
    '-d',
    'kaq_data',
    '-f',
    `/migrations/${name}`,
  ]);
}

try {
  run('docker', [...compose, 'up', '-d', '--wait', 'database', 'auth']);
  const session = await createSession('pr207-audit-retained');
  const cleanupIndex = dataMigrations.indexOf(cleanup);
  if (cleanupIndex < 0) throw new Error('cleanup migration is missing from the data ledger');
  for (const migration of dataMigrations.slice(0, cleanupIndex)) applyMigration(migration);
  seedExistingProgress(psql, session.user.id, sessionId);
  verifyBeforeCleanup(psql, session.user.id, sessionId);
  applyMigration(cleanup);
  const verification = readFileSync(
    resolve(root, 'test/data/verify-pr207-audit-function-cleanup.sql'),
    'utf8',
  )
    .replaceAll(":'user_id'", `'${session.user.id}'`)
    .replaceAll(":'session_id'", `'${sessionId}'`);
  psql(verification);
  applyMigration(cleanup);
  psql(verification);
  for (const migration of dataMigrations.slice(cleanupIndex + 1)) applyMigration(migration);
  run('docker', [...compose, 'up', '-d', '--wait', 'rest']);
  await waitForRest();
  run('bun', ['test', 'scripts/fundamentals-import-guest-real.test.ts']);
  console.log('PR207 audit cleanup retained-progress and guest-import integration passed');
} finally {
  run('docker', [...compose, 'down', '--volumes']);
}
