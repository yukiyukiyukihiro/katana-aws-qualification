import { legacyRecordAssets } from '../src/fundamentals/delivery/legacyRecordData';
import { readLessonRecordAsset } from '../src/fundamentals/delivery/recordAsset';
import { psql } from './current-candidate-test-shared';
import { finalQuestions, plan, sql, userId } from './verify-pr225-historical-legacy-load-fixture';

export const migrationUnitId = 'fundamentals.pr254-draft-migration';
export const failedHistoryUnitId = 'fundamentals.pr254-failed-history';
export const oldVersion = 'a'.repeat(64);
export const currentVersion = 'c'.repeat(64);
export const incompatibleUnitId = 'fundamentals.incompatible';
export const incompatibleOldVersion = 'd'.repeat(64);
export const incompatibleCurrentVersion = 'e'.repeat(64);
const legacy = legacyRecordAssets.assets[0];
if (!legacy) throw new Error('Missing historical lesson record fixture.');
export const oldAsset = readLessonRecordAsset(
  {
    ...legacy,
    contentVersion: oldVersion,
    unit: { ...legacy.unit, id: migrationUnitId },
  },
  migrationUnitId,
  oldVersion,
);
export const current = readLessonRecordAsset(
  { ...oldAsset, contentVersion: currentVersion },
  migrationUnitId,
  currentVersion,
);

export function seedPr254CurrentFixture(
  passedResponses: Record<number, unknown>,
  failedResponses: Record<number, unknown>,
) {
  const reorderedPlan = [...plan].reverse();
  const reorderedQuestions = [...finalQuestions].reverse();
  psql(`
insert into auth.users(id, email) values (${sql(userId)}, 'pr254-draft-migration@example.test');
insert into public.learning_state(user_id) values (${sql(userId)});
insert into public.published_fundamentals_catalogs(unit_id, content_version, content_hash, plan, final_questions)
values
  (${sql(migrationUnitId)}, ${sql(oldVersion)}, extensions.digest('pr254-migration-old', 'sha256'), ${sql(JSON.stringify(plan))}::jsonb, ${sql(JSON.stringify(finalQuestions))}::jsonb),
  (${sql(migrationUnitId)}, ${sql(currentVersion)}, extensions.digest('pr254-migration-current', 'sha256'), ${sql(JSON.stringify(plan))}::jsonb, ${sql(JSON.stringify(finalQuestions))}::jsonb);
insert into public.fundamentals_final_sessions(
  user_id, session_id, unit_id, content_version, catalog_hash, start_hash,
  question_order, responses, position, state, score, required_score, passed,
  started_at, revision
) values (
  ${sql(userId)}, '62626262-6262-4626-8626-626262626262', ${sql(migrationUnitId)}, ${sql(oldVersion)},
  extensions.digest('pr254-migration-old', 'sha256'), extensions.digest('pr254-migration-start', 'sha256'),
  ${sql(JSON.stringify(finalQuestions))}::jsonb, '{}'::jsonb, 5, 'draft', null, 10, null,
  '2026-01-02T00:00:00.000000Z', 2
);
insert into public.fundamentals_final_sessions(
  user_id, session_id, unit_id, content_version, catalog_hash, start_hash,
  question_order, responses, position, state, score, required_score, passed,
  started_at, submitted_at, submitted_received_at, submission_hash, revision
) values (
  ${sql(userId)}, '65656565-6565-4656-8656-656565656565', ${sql(migrationUnitId)}, ${sql(oldVersion)},
  extensions.digest('pr254-migration-old', 'sha256'), extensions.digest('pr254-submitted-start', 'sha256'),
  ${sql(JSON.stringify(finalQuestions))}::jsonb, ${sql(JSON.stringify(passedResponses))}::jsonb, 11,
  'submitted', 12, 10, true, '2026-01-01T00:00:00Z', '2026-01-01T01:00:00Z',
  '2026-01-01T01:00:00Z', extensions.digest('pr254-submitted', 'sha256'), 1
);
insert into public.fundamentals_unit_progress(
  user_id, unit_id, content_version, completed_slide_ids, completed_checkpoint_ids,
  furthest_plan_position, resume_stage, resume_step_id, active_final_session_id,
  passed_final_session_id, passed_at, revision
) values (
  ${sql(userId)}, ${sql(migrationUnitId)}, ${sql(oldVersion)},
  ${sql(JSON.stringify(plan.filter((step) => step.kind === 'slide').map((step) => step.id)))}::jsonb,
  ${sql(JSON.stringify(plan.filter((step) => step.kind === 'checkpoint').map((step) => step.id)))}::jsonb,
  ${plan.length}, 'final', null, '62626262-6262-4626-8626-626262626262',
  '65656565-6565-4656-8656-656565656565', '2026-01-01T01:00:00Z', 7
);
insert into public.published_fundamentals_catalogs(unit_id, content_version, content_hash, plan, final_questions)
values
  (${sql(failedHistoryUnitId)}, ${sql(oldVersion)}, extensions.digest('pr254-failed-old', 'sha256'), ${sql(JSON.stringify(plan))}::jsonb, ${sql(JSON.stringify(finalQuestions))}::jsonb),
  (${sql(failedHistoryUnitId)}, ${sql(currentVersion)}, extensions.digest('pr254-failed-current', 'sha256'), ${sql(JSON.stringify(plan))}::jsonb, ${sql(JSON.stringify(finalQuestions))}::jsonb);
insert into public.fundamentals_final_sessions(
  user_id, session_id, unit_id, content_version, catalog_hash, start_hash, question_order, responses, position, state, score, required_score, passed, started_at, revision
) values (
  ${sql(userId)}, '68686868-6868-4686-8686-686868686868', ${sql(failedHistoryUnitId)}, ${sql(oldVersion)},
  extensions.digest('pr254-failed-old', 'sha256'), extensions.digest('pr254-failed-draft', 'sha256'), ${sql(JSON.stringify(finalQuestions))}::jsonb, ${sql(JSON.stringify(passedResponses))}::jsonb, 5, 'draft', null, 10, null, '2026-01-02T00:00:00Z', 2
);
insert into public.fundamentals_final_sessions(
  user_id, session_id, unit_id, content_version, catalog_hash, start_hash, question_order, responses, position, state, score, required_score, passed, started_at, submitted_at, submitted_received_at, submission_hash, revision
) values (
  ${sql(userId)}, '69696969-6969-4696-8696-696969696969', ${sql(failedHistoryUnitId)}, ${sql(oldVersion)},
  extensions.digest('pr254-failed-old', 'sha256'), extensions.digest('pr254-failed-start', 'sha256'), ${sql(JSON.stringify(finalQuestions))}::jsonb, ${sql(JSON.stringify(failedResponses))}::jsonb, 11, 'submitted', 8, 10, false, '2026-01-01T00:00:00Z', '2026-01-01T01:00:00Z', '2026-01-01T01:00:00Z', extensions.digest('pr254-failed-submitted', 'sha256'), 1
);
insert into public.fundamentals_unit_progress(user_id, unit_id, content_version, completed_slide_ids, completed_checkpoint_ids, furthest_plan_position, resume_stage, resume_step_id, active_final_session_id, passed_final_session_id, passed_at, revision)
values (${sql(userId)}, ${sql(failedHistoryUnitId)}, ${sql(oldVersion)}, ${sql(JSON.stringify(plan.filter((step) => step.kind === 'slide').map((step) => step.id)))}::jsonb, ${sql(JSON.stringify(plan.filter((step) => step.kind === 'checkpoint').map((step) => step.id)))}::jsonb, ${plan.length}, 'final', null, '68686868-6868-4686-8686-686868686868', null, null, 7);
select set_config('request.jwt.claims', ${sql(JSON.stringify({ sub: userId, role: 'authenticated' }))}, false);
update public.fundamentals_final_sessions
   set responses = ${sql(JSON.stringify(passedResponses))}::jsonb, position = 5
 where session_id = '62626262-6262-4626-8626-626262626262';
insert into public.published_fundamentals_catalogs(unit_id, content_version, content_hash, plan, final_questions)
values
  (${sql(incompatibleUnitId)}, ${sql(incompatibleOldVersion)}, extensions.digest('pr254-incompatible-old', 'sha256'), ${sql(JSON.stringify(plan))}::jsonb, ${sql(JSON.stringify(finalQuestions))}::jsonb),
  (${sql(incompatibleUnitId)}, ${sql(incompatibleCurrentVersion)}, extensions.digest('pr254-incompatible-current', 'sha256'), ${sql(JSON.stringify(reorderedPlan))}::jsonb, ${sql(JSON.stringify(reorderedQuestions.map((question, position) => (position === 0 ? { ...question, correctChoiceIds: ['B'] } : question))))}::jsonb);
insert into public.fundamentals_final_sessions(
  user_id, session_id, unit_id, content_version, catalog_hash, start_hash,
  question_order, responses, position, state, score, required_score, passed,
  started_at, revision
) values (
  ${sql(userId)}, '64646464-6464-4646-8646-646464646464', ${sql(incompatibleUnitId)}, ${sql(incompatibleOldVersion)},
  extensions.digest('pr254-incompatible-old', 'sha256'), extensions.digest('pr254-incompatible-start', 'sha256'),
  ${sql(JSON.stringify(finalQuestions))}::jsonb, ${sql(JSON.stringify(passedResponses))}::jsonb, 4, 'draft', null,
  10, null, '2026-01-03T00:00:00.000000Z', 2
);
`);
}
