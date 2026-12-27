import { readSqlManifest } from '../test/data/sql-manifest.ts';
import {
  startCandidateDatabase,
  stopCandidateDatabase,
} from './current-candidate-integration-shared.ts';
import { psqlAsDatabaseOwner } from './current-candidate-test-shared';

try {
  await startCandidateDatabase([
    '202612050006_fundamentals_progress_current_candidate.sql',
    '202612050007_fundamentals_progress_cutover_guard.sql',
    '202612050008_fundamentals_progress_retirement.sql',
  ]);
  psqlAsDatabaseOwner(readSqlManifest('verify-fundamentals-progress-cutover-guard.sql'));
  console.log('current candidate cutover guard integration passed');
} finally {
  stopCandidateDatabase();
}
