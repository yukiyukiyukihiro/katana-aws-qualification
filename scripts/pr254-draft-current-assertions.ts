import { expect } from 'bun:test';
import { readCurrentCandidateSnapshot } from '../src/fundamentals/state/currentCandidateSnapshot';
import { lessonQuestionRef } from '../src/fundamentals/state/grade';
import { psql } from './current-candidate-test-shared';
import {
  current,
  currentVersion,
  failedHistoryUnitId,
  incompatibleCurrentVersion,
  incompatibleOldVersion,
  incompatibleUnitId,
  migrationUnitId,
  oldVersion,
} from './pr254-draft-current-fixture';
import { verifyFailedSubmittedHistory, verifySubmittedHistory } from './pr254-submitted-history-test';
import { client, sql, userId } from './verify-pr225-historical-legacy-load-fixture';

export async function verifyPr254Migration() {
  await verifySubmittedHistory(migrationUnitId, oldVersion, currentVersion);
  await client.rpc('ensure_fundamentals_progress_current_candidate_for_current_user', {
    p_unit_id: failedHistoryUnitId,
    p_content_version: currentVersion,
    p_generation: 0,
  });
  await verifyFailedSubmittedHistory(failedHistoryUnitId, oldVersion, currentVersion);
  psql(`
do $$
begin
  if not exists (
    select 1
      from public.fundamentals_progress_current_candidate
     where user_id = ${sql(userId)}
       and unit_id = ${sql(migrationUnitId)}
       and snapshot #>> array['legacy', 'sourceSnapshot', 'byVersion', ${sql(currentVersion)}, 'customMarker'] = 'preserve-me'
  ) then
    raise exception 'unmodeled progress fields were not preserved';
  end if;
end $$;
`);
  const loaded = await client.rpc<unknown>('load_fundamentals_progress_current_candidate', {
    p_expected_generation: 0,
  });
  const snapshot = readCurrentCandidateSnapshot(loaded, current);
  if (!snapshot) throw new Error('Migrated current-candidate snapshot is missing.');
  expect(snapshot.contentVersion).toBe(currentVersion);
  expect(snapshot.progress.activeFinalSessionId).toBe('62626262-6262-4626-8626-626262626262');
  expect(snapshot.progress.furthestPlanPosition).toBe(
    current.steps.filter((step) => step.kind !== 'final').length,
  );
  expect(snapshot.sessions).toHaveLength(1);
  expect(snapshot.sessions[0]).toMatchObject({
    sessionId: '62626262-6262-4626-8626-626262626262',
    state: 'draft',
    position: 5,
  });
  expect(Object.keys(snapshot.sessions[0]?.responses ?? {})).toHaveLength(12);

  const draft = snapshot.sessions[0];
  if (!draft) throw new Error('Migrated draft session is missing.');
  const first = current.finalQuestions[0];
  if (!first) throw new Error('Current final question is missing.');
  const saved = await client.rpc<unknown>('save_fundamentals_final_response_current_candidate', {
    p_session_id: draft.sessionId,
    p_expected_revision: draft.revision,
    p_position: 0,
    p_question_ref: lessonQuestionRef(first),
    p_selected: first.correct,
    p_expected_generation: 0,
    p_receipt_id: '63636363-6363-4636-8636-636363636363',
    p_duration_ms: 20,
    p_cursor_position: 5,
  });
  const afterSave = readCurrentCandidateSnapshot(saved, current);
  if (!afterSave?.sessions[0]) throw new Error('Migrated response save omitted the draft.');
  const finalized = await client.rpc<unknown>('finalize_fundamentals_final_current_candidate', {
    p_session_id: draft.sessionId,
    p_expected_revision: afterSave.sessions[0].revision,
    p_expected_generation: 0,
  });
  const result = readCurrentCandidateSnapshot(finalized, current);
  expect(result?.sessions[0]).toMatchObject({ state: 'submitted', score: 12, passed: true });
  await expect(
    client.rpc('ensure_fundamentals_progress_current_candidate_for_current_user', {
      p_unit_id: incompatibleUnitId,
      p_content_version: incompatibleCurrentVersion,
      p_generation: 0,
    }),
  ).rejects.toThrow('fundamentals draft migration is incompatible');
  const incompatibleOld = await client.rpc<Record<string, unknown>>('load_fundamentals_snapshot', {
    p_unit_id: incompatibleUnitId,
    p_content_version: incompatibleOldVersion,
    p_expected_generation: 0,
  });
  expect(incompatibleOld.contentVersion).toBe(incompatibleOldVersion);
  expect(
    Object.keys(
      (incompatibleOld.sessions as Array<{ responses: Record<string, unknown> }>)[0]?.responses ?? {},
    ),
  ).toHaveLength(12);
}
