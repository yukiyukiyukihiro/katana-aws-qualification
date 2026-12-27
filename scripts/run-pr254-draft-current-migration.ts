import { expect } from 'bun:test';
import { readLessonSnapshot } from '../src/fundamentals/state/snapshotCodec';
import { startCandidateDatabase, stopCandidateDatabase } from './current-candidate-integration-shared';
import { psql } from './current-candidate-test-shared';
import { verifyPr254Migration } from './pr254-draft-current-assertions';
import {
  current,
  migrationUnitId,
  oldAsset,
  oldVersion,
  seedPr254CurrentFixture,
} from './pr254-draft-current-fixture';
import { failedResponses, passedResponses } from './pr254-submitted-history-test';
import { applyPr254AfterRetirement, pr254TestMigrations } from './pr254-test-migrations';
import { client, sql, userId } from './verify-pr225-historical-legacy-load-fixture';

try {
  await startCandidateDatabase(pr254TestMigrations);
  seedPr254CurrentFixture(passedResponses, failedResponses);
  await client.rpc('initialize_learning_state', {});
  const oldRaw = await client.rpc<unknown>('load_fundamentals_snapshot', {
    p_unit_id: migrationUnitId,
    p_content_version: oldVersion,
    p_expected_generation: 0,
  });
  const oldSnapshot = readLessonSnapshot(oldRaw, oldAsset);
  expect(
    Object.keys(oldSnapshot.sessions.find((session) => session.state === 'draft')?.responses ?? {}),
  ).toHaveLength(12);
  psql(`
set role service_role;
select set_config('request.jwt.claim.role', 'service_role', false);
select public.backfill_fundamentals_progress_current_candidate(0);
select public.audit_fundamentals_progress_current_candidate(0);
select public.retire_fundamentals_progress_current_candidate(0);
reset role;
`);
  applyPr254AfterRetirement();
  psql(`
update public.fundamentals_progress_current_candidate
   set snapshot = jsonb_set(snapshot,
     array['legacy', 'sourceSnapshot', 'byVersion', ${sql(oldVersion)}, 'customMarker'],
     '"preserve-me"'::jsonb, true)
 where user_id = ${sql(userId)} and unit_id = ${sql(migrationUnitId)};
`);
  await client.rpc('ensure_fundamentals_progress_current_candidate_for_current_user', {
    p_unit_id: current.unit.id,
    p_content_version: current.contentVersion,
    p_generation: 0,
  });
  await verifyPr254Migration();
  console.log(
    'PR254 unfinished member draft migrated to current catalog with answers, cursor, and grading preserved',
  );
} finally {
  stopCandidateDatabase();
}
