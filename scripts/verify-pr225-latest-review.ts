import {
  startCandidateDatabase,
  stopCandidateDatabase,
} from './current-candidate-integration-shared.ts';
import { requestAsRole } from '../test/data/rest-client.ts';
import { psql, psqlAsDatabaseOwner } from './current-candidate-test-shared.ts';
import {
  userId,
  generation,
  auditUnit,
  requiredUnit,
  replayUnit,
  version,
  requiredSessionId,
  replaySessionId,
  sqlLiteral,
  finalQuestions,
  catalogSql,
  rpc,
  requiredPlan,
  replayPlan,
} from './verify-pr225-latest-review-fixture.ts';

try {
  await startCandidateDatabase([
    '202612050006_fundamentals_progress_current_candidate.sql',
    '202612050007_fundamentals_progress_cutover_guard.sql',
  ]);
  psql(`
    insert into auth.users(id, email) values (${sqlLiteral(userId)}, 'pr225-latest-review@example.test');
    insert into public.learning_state(user_id) values (${sqlLiteral(userId)});
    ${catalogSql(auditUnit, [{ position: 1, kind: 'slide', id: 'audit-slide', required: true }], finalQuestions('audit'))}
    ${catalogSql(requiredUnit, requiredPlan, finalQuestions('required'))}
    ${catalogSql(replayUnit, replayPlan, finalQuestions('replay'))}
  `);

  await rpc('ensure_fundamentals_progress_current_candidate_for_current_user', {
    p_unit_id: auditUnit,
    p_content_version: version,
    p_generation: generation,
  });
  await rpc('ensure_fundamentals_progress_current_candidate_for_current_user', {
    p_unit_id: requiredUnit,
    p_content_version: version,
    p_generation: generation,
  });
  await rpc('ensure_fundamentals_progress_current_candidate_for_current_user', {
    p_unit_id: replayUnit,
    p_content_version: version,
    p_generation: generation,
  });

  psqlAsDatabaseOwner(`
    set role service_role;
    select set_config('request.jwt.claim.role', 'service_role', false);
    do $$ declare result jsonb; begin
      select public.audit_fundamentals_progress_current_candidate(${generation}) into result;
      if result->>'mismatchRows' <> '0' then
        raise exception 'blank candidate-only seed was not accepted: %', result;
      end if;
    end $$;
    reset role;
  `);

  psqlAsDatabaseOwner(`
    update public.fundamentals_progress_current_candidate
       set snapshot = jsonb_set(snapshot, '{reached}', '["unexpected"]'::jsonb, true)
     where user_id = ${sqlLiteral(userId)} and unit_id = ${sqlLiteral(auditUnit)};
    set role service_role;
    select set_config('request.jwt.claim.role', 'service_role', false);
    do $$ declare result jsonb; begin
      select public.audit_fundamentals_progress_current_candidate(${generation}) into result;
      if (result->>'mismatchRows')::integer = 0 then
        raise exception 'audit missed unexpected candidate-only progress: %', result;
      end if;
    end $$;
    reset role;
  `);

  psqlAsDatabaseOwner(`
    update public.fundamentals_progress_current_candidate
       set snapshot = jsonb_set(
         jsonb_set(
           jsonb_set(snapshot, '{reached}', '["replay-slide"]'::jsonb, true),
           '{legacy,sourceSnapshot,byVersion,${version},completedSlideIds}',
           '["replay-slide"]'::jsonb, true
         ),
         '{legacy,sourceSnapshot,byVersion,${version},furthestPlanPosition}',
         '1'::jsonb, true
       )
     where user_id = ${sqlLiteral(userId)} and unit_id = ${sqlLiteral(replayUnit)};
    drop table public.fundamentals_unit_progress;
  `);

  const rejected = await requestAsRole(
    '/rpc/start_fundamentals_final_current_candidate',
    'authenticated',
    userId,
    {
      method: 'POST',
      body: {
        p_session_id: requiredSessionId,
        p_unit_id: requiredUnit,
        p_content_version: version,
        p_expected_progress_revision: 0,
        p_expected_generation: generation,
      },
    },
  );
  if (rejected.ok || !(await rejected.text()).includes('required steps are incomplete')) {
    throw new Error('final start accepted an incomplete required plan');
  }

  const firstStart = await rpc<Record<string, unknown>>('start_fundamentals_final_current_candidate', {
    p_session_id: replaySessionId,
    p_unit_id: replayUnit,
    p_content_version: version,
    p_expected_progress_revision: 0,
    p_expected_generation: generation,
  });
  const replayed = await rpc<Record<string, unknown>>('start_fundamentals_final_current_candidate', {
    p_session_id: replaySessionId,
    p_unit_id: replayUnit,
    p_content_version: version,
    p_expected_progress_revision: 0,
    p_expected_generation: generation,
  });
  if (firstStart.revision !== replayed.revision) throw new Error('final start replay advanced revision');
  const replaySnapshot = replayed.snapshot as Record<string, unknown>;
  const replayLegacy = replaySnapshot.legacy as Record<string, unknown>;
  const finalSessions = replayLegacy.finalSessions as Record<string, unknown>;
  if (!finalSessions || Object.keys(finalSessions).filter((id) => id === replaySessionId).length !== 1)
    throw new Error('final start replay duplicated the session');

  console.log('PR225 latest review regression passed');
} finally {
  stopCandidateDatabase();
}
