import { strict as assert } from 'node:assert';

import {
  client,
  contentVersion,
  createSession,
  databaseQuery,
  snapshot,
  unitId,
} from './verify-guest-import-production-catalog-fixture.ts';

export async function verifyReachability() {
  const member = await createSession('p2-step-reachability');
  const api = client(member.user.id);
  await api.rpc('initialize_learning_state', {});
  await api.rpc('ensure_fundamentals_progress_current_candidate_for_current_user', {
    p_unit_id: unitId,
    p_content_version: contentVersion,
    p_generation: 0,
  });
  const steps = JSON.parse(
    databaseQuery(
      `select jsonb_agg(value order by (value->>'position')::integer) from jsonb_array_elements((select plan from public.published_fundamentals_catalogs where unit_id = '${unitId}' and content_version = '${contentVersion}')) entry(value) where coalesce((value->>'required')::boolean, false) and value->>'kind' <> 'final'`,
    ),
  ) as Array<{ id: string; kind: 'slide' | 'checkpoint' }>;
  const skipped = steps[1];
  if (!skipped) throw new Error('production catalog has no second required step');
  let error: unknown;
  try {
    await api.rpc('record_fundamentals_step_current_candidate', {
      p_unit_id: unitId,
      p_content_version: contentVersion,
      p_kind: skipped.kind,
      p_step_id: skipped.id,
      p_selected: skipped.kind === 'checkpoint' ? [] : null,
      p_expected_revision: 0,
      p_expected_generation: 0,
      p_receipt_id: 'd6000000-0000-4000-8000-000000000001',
      p_duration_ms: 10,
    });
  } catch (caught) {
    error = caught;
  }
  assert.ok(error);
  assert.match(String(error), /not yet reachable/);
  const current = await snapshot(member.user.id);
  assert.deepEqual(current.progress.completedSlideIds, []);
  assert.deepEqual(current.progress.completedCheckpointIds, []);
  assert.equal(current.progress.furthestPlanPosition, 0);
}
