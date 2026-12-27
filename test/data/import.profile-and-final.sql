begin;

insert into auth.users (id, email) values
  ('88888888-8888-4888-8888-888888888888', 'fundamentals-import@example.test');

insert into public.published_fundamentals_catalogs (
  unit_id, content_version, content_hash, plan, final_questions
)
select
  'import-unit',
  'v1',
  extensions.digest('fundamentals-import-v1', 'sha256'),
  jsonb_build_array(
    jsonb_build_object('position', 1, 'kind', 'slide', 'id', 'slide-1', 'required', true),
    jsonb_build_object(
      'position', 2, 'kind', 'checkpoint', 'id', 'check-1', 'required', true,
      'question', jsonb_build_object(
        'questionId', 'check-1', 'revision', 1, 'sourceVersion', 'v1', 'category', 'import',
        'selectionPolarity', 'correct', 'requiredChoices', 1,
        'choiceIds', jsonb_build_array('a', 'b'), 'correctChoiceIds', jsonb_build_array('a'),
        'explanationRef', 'check-1-explanation'
      )
    )
  ),
  jsonb_agg(
    jsonb_build_object(
      'position', item - 1,
      'questionId', 'final-' || item,
      'revision', 1,
      'sourceVersion', 'v1',
      'category', 'import',
      'selectionPolarity', case when item % 4 in (1, 3) then 'correct' else 'incorrect' end,
      'requiredChoices', case when item % 4 in (1, 2) then 1 else 2 end,
      'choiceIds', jsonb_build_array('a', 'b', 'c'),
      'correctChoiceIds', case when item % 4 in (1, 2) then jsonb_build_array('a') else jsonb_build_array('a', 'b') end
    ) order by item
  )
from generate_series(1, 12) questions(item);

set local role authenticated;
select set_config(
  'request.jwt.claims',
  jsonb_build_object('sub', '88888888-8888-4888-8888-888888888888', 'role', 'authenticated')::text,
  true
);

do $test$
declare
  v_manifest uuid := '81111111-1111-4111-8111-111111111111';
  v_session uuid := '82222222-2222-4222-8222-222222222222';
  v_payload jsonb;
  v_order jsonb;
  v_responses jsonb := '{}'::jsonb;
  v_event_ids jsonb := '[]'::jsonb;
  v_position integer;
  v_question jsonb;
  v_selected jsonb;
  v_second_manifest uuid := '83333333-3333-4333-8333-333333333333';
  v_invalid_manifest uuid := '83444444-4444-4444-8444-444444444444';
  v_infinite_manifest uuid := '83555555-5555-4555-8555-555555555555';
  v_missing_receipt_manifest uuid := '83666666-6666-4666-8666-666666666666';
  v_canonical_uuid_manifest uuid := '84222222-2222-4222-8222-222222222222';
  v_missing_checkpoint_ref_manifest uuid := '84333333-3333-4333-8333-333333333333';
  v_missing_final_ref_manifest uuid := '84444444-4444-4444-8444-444444444444';
  v_missing_final_selected_manifest uuid := '84555555-5555-4555-8555-555555555555';
  v_incomplete_manifest uuid := '83777777-7777-4777-8777-777777777777';
  v_out_of_range_manifest uuid := '83888888-8888-4888-8888-888888888888';
  v_noncontiguous_manifest uuid := '83999999-9999-4999-8999-999999999999';
  v_resume_manifest uuid := '84000000-0000-4000-8000-000000000000';
  v_revisit_manifest uuid := '84111111-1111-4111-8111-111111111111';
  v_conflict jsonb;
  v_bad jsonb;
  v_revisit jsonb;
begin
  perform public.initialize_learning_state();
  select jsonb_agg(
    jsonb_build_object(
      'position', item - 1,
      'questionId', 'final-' || item,
      'revision', 1,
      'sourceVersion', 'v1'
    ) order by item
  ) into v_order from generate_series(1, 12) questions(item);

  for v_position in 0..11 loop
    v_question := jsonb_build_object(
      'requiredChoices', case when (v_position + 1) % 4 in (1, 2) then 1 else 2 end,
      'correctChoiceIds', case when (v_position + 1) % 4 in (1, 2) then jsonb_build_array('a') else jsonb_build_array('a', 'b') end
    );
    v_selected := case
      when v_position = 10 then '[]'::jsonb
      when v_position = 11 then jsonb_build_array('a')
      else v_question->'correctChoiceIds'
    end;
    v_responses := jsonb_set(v_responses, array[v_position::text], jsonb_build_object(
      'questionRef', (v_order->v_position) - 'position',
      'selected', v_selected,
      'selectedAt', '2026-11-20T00:00:0' || (v_position % 10)::text || 'Z',
      'durationMs', 100 + v_position
    ));
    v_event_ids := v_event_ids || jsonb_build_array(
      ('84444444-4444-4444-8444-' || lpad((v_position + 1)::text, 12, '0'))::uuid
    );
  end loop;

  v_payload := jsonb_build_object(
    'unitId', 'import-unit',
    'contentVersion', 'v1',
    'completedSlideIds', jsonb_build_array('slide-1'),
    'completedCheckpointIds', jsonb_build_array('check-1'),
    'furthestPlanPosition', 2,
    'resumeStage', 'result',
    'resumeStepId', null,
    'checkpointReceipts', jsonb_build_array(jsonb_build_object(
      'stepId', 'check-1',
      'receiptId', '85555555-5555-4555-8555-555555555555',
      'questionRef', jsonb_build_object('questionId', 'check-1', 'revision', 1, 'sourceVersion', 'v1'),
      'selected', jsonb_build_array('a'),
      'answeredAt', '2026-11-20T00:00:00Z',
      'durationMs', 1200
    )),
    'activeFinal', null,
    'submittedFinals', jsonb_build_array(jsonb_build_object(
      'sessionId', v_session,
      'startedAt', '2026-11-20T00:00:00Z',
      'questionOrder', v_order,
      'responses', v_responses,
      'submittedAt', '2026-11-20T00:05:00Z',
      'eventIds', v_event_ids
    ))
  );
  perform public.begin_migration(
    0, v_manifest, 'fundamentals-progress-local-storage', 1,
    repeat('a', 64), 1
  );
  perform public.import_fundamentals_unit(0, v_manifest, 'import-unit:v1', v_payload);
  perform public.import_fundamentals_unit(0, v_manifest, 'import-unit:v1', v_payload);
  perform public.complete_migration(0, v_manifest);
  perform public.import_fundamentals_unit(0, v_manifest, 'import-unit:v1', v_payload);
  begin
    perform public.import_fundamentals_unit(
      0, v_manifest, 'import-unit:v1', jsonb_set(v_payload, '{resumeStage}', '"final"'::jsonb)
    );
    raise exception 'completed manifest accepted a different source hash';
  exception when sqlstate '23505' then null;
  end;
  perform public.begin_migration(0, v_missing_receipt_manifest, 'fundamentals-progress-local-storage', 1, repeat('e', 64), 1);
  begin
    perform public.import_fundamentals_unit(
      0, v_missing_receipt_manifest, 'import-unit:v1', jsonb_set(v_payload, '{checkpointReceipts}', '[]'::jsonb)
    );
    raise exception 'completed checkpoint without its receipt was accepted';
  exception when sqlstate '22023' then null;
  end;
  perform public.begin_migration(0, v_canonical_uuid_manifest, 'fundamentals-progress-local-storage', 1, repeat('a', 63) || '5', 1);
  v_bad := jsonb_set(v_payload, '{checkpointReceipts}', jsonb_build_array(
    jsonb_build_object(
      'stepId', 'check-1', 'receiptId', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      'questionRef', jsonb_build_object('questionId', 'check-1', 'revision', 1, 'sourceVersion', 'v1'),
      'selected', jsonb_build_array('a'), 'answeredAt', '2026-11-20T00:00:00Z', 'durationMs', 1200
    ),
    jsonb_build_object(
      'stepId', 'check-1', 'receiptId', 'AAAAAAAA-AAAA-4AAA-8AAA-AAAAAAAAAAAA',
      'questionRef', jsonb_build_object('questionId', 'check-1', 'revision', 1, 'sourceVersion', 'v1'),
      'selected', jsonb_build_array('a'), 'answeredAt', '2026-11-20T00:01:00Z', 'durationMs', 1200
    )
  ));
  begin
    perform public.import_fundamentals_unit(0, v_canonical_uuid_manifest, 'import-unit:v1', v_bad);
    raise exception 'case-variant checkpoint receipt UUIDs were accepted';
  exception when sqlstate '22023' then null;
  end;
  perform public.begin_migration(0, v_missing_checkpoint_ref_manifest, 'fundamentals-progress-local-storage', 1, repeat('a', 63) || '6', 1);
  begin
    perform public.import_fundamentals_unit(0, v_missing_checkpoint_ref_manifest, 'import-unit:v1',
      jsonb_set(v_payload, '{checkpointReceipts,0}', (v_payload->'checkpointReceipts'->0) - 'questionRef'));
    raise exception 'checkpoint receipt without questionRef was accepted';
  exception when sqlstate '22023' then null;
  end;
  perform public.begin_migration(0, v_missing_final_ref_manifest, 'fundamentals-progress-local-storage', 1, repeat('a', 63) || '7', 1);
