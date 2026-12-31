import {
  psql,
  startCandidateDatabase,
  stopCandidateDatabase,
} from './current-candidate-integration-shared.ts';
import { readSqlManifest } from '../test/data/sql-manifest.ts';

const migrationFiles = [
  '202612050006_fundamentals_progress_current_candidate.sql',
  '202612050007_fundamentals_progress_cutover_guard.sql',
  '202612050008_fundamentals_progress_retirement.sql',
  '202612050009_fundamentals_progress_attempt_watermarks.sql',
] as const;
try {
  await startCandidateDatabase(migrationFiles);
  psql(readSqlManifest('verify-fundamentals-attempt-watermarks.sql'));
  console.log('fundamentals guest attempt watermark regression passed');
} finally {
  stopCandidateDatabase();
}
