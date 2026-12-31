
do $$
declare
  u uuid := '90909090-9090-4090-9090-909090909090';
  unit text := 'fundamentals.attempt-watermark';
  ver text := 'attempt-v1';
  checkpoint text := 'attempt-checkpoint';
  checkpoint_ref jsonb := jsonb_build_object(
    'questionId', 'attempt-checkpoint-question', 'revision', 1, 'sourceVersion', 'attempt-v1'
  );
  questions jsonb;
  question_order jsonb;
  responses jsonb;
  event_ids jsonb;
  payload jsonb;
  attempt integer;
  prior integer;
begin
  select jsonb_agg(jsonb_build_object(
    'position', i, 'questionId', 'attempt-final-' || (i + 1),
    'revision', 1, 'sourceVersion', ver, 'category', 'attempts',
    'selectionPolarity', 'correct', 'requiredChoices', 1,
    'choiceIds', jsonb_build_array('a', 'b'), 'correctChoiceIds', jsonb_build_array('a')
  ) order by i) into questions from generate_series(0, 11) i;
  select jsonb_agg(jsonb_build_object(
    'position', i, 'questionId', 'attempt-final-' || (i + 1),
    'revision', 1, 'sourceVersion', ver
  ) order by i) into question_order from generate_series(0, 11) i;
  select jsonb_object_agg(i::text, jsonb_build_object(
    'questionRef', jsonb_build_object(
      'questionId', 'attempt-final-' || (i + 1), 'revision', 1, 'sourceVersion', ver
    ),
    'selected', case when i = 0 then '["b"]'::jsonb else '["a"]'::jsonb end,
    'selectedAt', '2026-12-06T00:01:00Z', 'durationMs', 120
  )) into responses from generate_series(0, 11) i;
  select jsonb_agg((case when i = 0 then '90909090-9090-4090-9090-909090909014'
    else '90909090-9090-4090-9090-90909090' || lpad((16 + i)::text, 4, '0') end)::uuid order by i)
    into event_ids from generate_series(0, 11) i;
  payload := jsonb_build_object(
    'unitId', unit, 'contentVersion', ver, 'completedSlideIds', '[]'::jsonb,
    'completedCheckpointIds', jsonb_build_array(checkpoint), 'furthestPlanPosition', 1,
    'resumeStage', 'final', 'resumeStepId', null,
    'checkpointReceipts', jsonb_build_array(jsonb_build_object(
      'stepId', checkpoint, 'receiptId', '90909090-9090-4090-9090-909090909002',
      'questionRef', checkpoint_ref, 'selected', '["b"]'::jsonb,
      'answeredAt', '2026-12-06T00:00:00Z', 'durationMs', 100
    )), 'activeFinal', null,
    'submittedFinals', jsonb_build_array(jsonb_build_object(
      'sessionId', '90909090-9090-4090-9090-909090909011',
      'startedAt', '2026-12-06T00:00:10Z', 'questionOrder', question_order,
      'responses', responses, 'submittedAt', '2026-12-06T00:02:00Z', 'eventIds', event_ids
    ))
  );
  perform set_config('request.jwt.claim.role', 'service_role', false);
  execute 'drop table public.fundamentals_unit_progress';
  perform public.install_fundamentals_current_candidate_retired_rpc_wrappers();
  perform set_config('request.jwt.claim.role', 'authenticated', false);
  perform set_config('request.jwt.claim.sub', u::text, false);
  perform public.import_fundamentals_unit_current_candidate(
    0, '90909090-9090-4090-9090-909090909020', unit || ':' || ver, payload
  );

  select jsonb_object_agg(i::text, jsonb_build_object(
    'questionRef', jsonb_build_object(
      'questionId', 'attempt-final-' || (i + 1), 'revision', 1, 'sourceVersion', ver
    ), 'selected', '["a"]'::jsonb,
    'selectedAt', '2026-12-06T00:03:00Z', 'durationMs', 120
  )) into responses from generate_series(0, 11) i;
  select jsonb_agg((case when i = 0 then '90909090-9090-4090-9090-909090909015'
    else '90909090-9090-4090-9090-90909091' || lpad((16 + i)::text, 4, '0') end)::uuid order by i)
    into event_ids from generate_series(0, 11) i;
  payload := jsonb_set(payload, '{checkpointReceipts,0,receiptId}',
    to_jsonb('90909090-9090-4090-9090-909090909003'::text), true);
  payload := jsonb_set(payload, '{checkpointReceipts,0,selected}', '["a"]'::jsonb, true);
  payload := jsonb_set(payload, '{submittedFinals,0}', jsonb_build_object(
    'sessionId', '90909090-9090-4090-9090-909090909012',
    'startedAt', '2026-12-06T00:03:10Z', 'questionOrder', question_order,
    'responses', responses, 'submittedAt', '2026-12-06T00:05:00Z', 'eventIds', event_ids
  ), true);
  perform public.import_fundamentals_unit_current_candidate(
    0, '90909090-9090-4090-9090-909090909021', unit || ':' || ver, payload
  );

  select attempt_number, prior_incorrect_count into attempt, prior
    from public.learning_events where event_id = '90909090-9090-4090-9090-909090909002';
  if attempt <> 2 or prior <> 1 then raise exception 'wrong checkpoint stats %/%', attempt, prior; end if;
  select attempt_number, prior_incorrect_count into attempt, prior
    from public.learning_events where event_id = '90909090-9090-4090-9090-909090909003';
  if attempt <> 3 or prior <> 2 then raise exception 'correct checkpoint stats %/%', attempt, prior; end if;
  select attempt_number, prior_incorrect_count into attempt, prior
    from public.learning_events where event_id = '90909090-9090-4090-9090-909090909014';
  if attempt <> 2 or prior <> 1 then raise exception 'wrong final stats %/%', attempt, prior; end if;
  select attempt_number, prior_incorrect_count into attempt, prior
    from public.learning_events where event_id = '90909090-9090-4090-9090-909090909015';
  if attempt <> 3 or prior <> 2 then raise exception 'correct final stats %/%', attempt, prior; end if;
end $$;
