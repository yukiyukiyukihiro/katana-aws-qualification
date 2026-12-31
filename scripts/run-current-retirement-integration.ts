import { readSqlManifest } from '../test/data/sql-manifest.ts';
import {
  startCandidateDatabase,
  stopCandidateDatabase,
} from './current-candidate-integration-shared.ts';
import { psqlAsDatabaseOwner } from './current-candidate-test-shared.ts';

try {
  await startCandidateDatabase([
    '202612050006_fundamentals_progress_current_candidate.sql',
    '202612050007_fundamentals_progress_cutover_guard.sql',
    '202612050008_fundamentals_progress_retirement.sql',
  ]);
  psqlAsDatabaseOwner(readSqlManifest('verify-fundamentals-progress-cutover-guard.sql'));
  psqlAsDatabaseOwner(readSqlManifest('verify-fundamentals-progress-retirement.sql'));
  console.log('current candidate retirement integration passed');
} finally {
  if (process.env.KAQ_KEEP_SERVICES !== 'true') stopCandidateDatabase();
}
