import { mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { readSqlManifest, verificationSqlNames } from './sql-manifest.ts';

const generatedSqlDir = `test/data/.generated-sql-${process.pid}`;

export function verificationFile(name: string) {
  return `/verification/.generated-sql-${process.pid}/${name}`;
}

export function prepareVerificationSql() {
  mkdirSync(generatedSqlDir, { recursive: true });
  for (const name of verificationSqlNames) {
    writeFileSync(`${generatedSqlDir}/${name}`, readSqlManifest(name));
  }
}

export function removeVerificationSql() {
  rmSync(generatedSqlDir, { recursive: true, force: true });
}
