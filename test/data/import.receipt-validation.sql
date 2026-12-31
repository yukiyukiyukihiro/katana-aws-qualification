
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
