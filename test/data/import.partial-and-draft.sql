  begin
    perform public.import_fundamentals_unit(0, v_missing_final_ref_manifest, 'import-unit:v1',
      jsonb_set(v_payload, '{submittedFinals,0,responses,0}', (v_payload->'submittedFinals'->0->'responses'->'0') - 'questionRef'));
    raise exception 'final response without questionRef was accepted';
  exception when sqlstate '22023' then null;
  end;
  perform public.begin_migration(0, v_missing_final_selected_manifest, 'fundamentals-progress-local-storage', 1, repeat('a', 63) || '8', 1);
  begin
    perform public.import_fundamentals_unit(0, v_missing_final_selected_manifest, 'import-unit:v1',
      jsonb_set(v_payload, '{submittedFinals,0,responses,0}', (v_payload->'submittedFinals'->0->'responses'->'0') - 'selected'));
    raise exception 'final response without selected was accepted';
  exception when sqlstate '22023' then null;
  end;
  perform public.begin_migration(0, v_incomplete_manifest, 'fundamentals-progress-local-storage', 1, repeat('f', 64), 1);
  v_bad := jsonb_set(jsonb_set(jsonb_set(jsonb_set(v_payload, '{completedSlideIds}', '[]'::jsonb),
    '{completedCheckpointIds}', '[]'::jsonb), '{checkpointReceipts}', '[]'::jsonb), '{furthestPlanPosition}', '0'::jsonb);
  begin
    perform public.import_fundamentals_unit(0, v_incomplete_manifest, 'import-unit:v1', v_bad);
    raise exception 'submitted final without completed lesson steps was accepted';
  exception when sqlstate '22023' then null;
  end;
  perform public.begin_migration(0, v_out_of_range_manifest, 'fundamentals-progress-local-storage', 1, repeat('a', 63) || '1', 1);
  begin
    perform public.import_fundamentals_unit(
      0, v_out_of_range_manifest, 'import-unit:v1', jsonb_set(v_payload, '{furthestPlanPosition}', '3'::jsonb)
    );
    raise exception 'out-of-range lesson position was accepted';
  exception when sqlstate '22023' then null;
  end;
  perform public.begin_migration(0, v_noncontiguous_manifest, 'fundamentals-progress-local-storage', 1, repeat('a', 63) || '2', 1);
  begin
    perform public.import_fundamentals_unit(
      0, v_noncontiguous_manifest, 'import-unit:v1', jsonb_set(v_payload, '{completedSlideIds}', '[]'::jsonb)
    );
    raise exception 'noncontiguous lesson completion was accepted';
  exception when sqlstate '22023' then null;
  end;
  perform public.begin_migration(0, v_resume_manifest, 'fundamentals-progress-local-storage', 1, repeat('a', 63) || '3', 1);
  v_bad := jsonb_set(jsonb_set(v_payload, '{resumeStage}', '"slide"'::jsonb), '{resumeStepId}', '"slide-1"'::jsonb);
  begin
    perform public.import_fundamentals_unit(0, v_resume_manifest, 'import-unit:v1', v_bad);
    raise exception 'inconsistent result resume state was accepted';
  exception when sqlstate '22023' then null;
  end;
  if (select count(*) from public.migration_items
    where user_id = '88888888-8888-4888-8888-888888888888' and manifest_id = v_manifest) <> 1
    or exists (select 1 from public.migration_items where manifest_id in (
      v_missing_receipt_manifest, v_canonical_uuid_manifest, v_missing_checkpoint_ref_manifest,
      v_missing_final_ref_manifest, v_missing_final_selected_manifest, v_incomplete_manifest, v_out_of_range_manifest,
      v_noncontiguous_manifest, v_resume_manifest
    )) then
    raise exception 'invalid or completed fundamentals imports changed migration receipts';
  end if;
  if public.load_fundamentals_snapshot('import-unit', 'v1', 0)->'progress'->>'resumeStage' is distinct from 'result'
    or public.load_fundamentals_snapshot('import-unit', 'v1', 0)->'progress'->'resumeStepId' is distinct from 'null'::jsonb then
    raise exception 'submitted guest import did not resume at the result without a lesson step id';
  end if;
  if public.load_fundamentals_progress_summaries(
    jsonb_build_array(jsonb_build_object('unitId', 'import-unit', 'contentVersion', 'v1')), 0
  )->0->>'latestScore' is distinct from '10' then
    raise exception 'progress summary did not read the owner submitted result';
  end if;

  perform public.begin_migration(0, v_revisit_manifest, 'fundamentals-progress-local-storage', 1, repeat('a', 63) || '4', 1);
  v_revisit := jsonb_set(v_payload, '{checkpointReceipts}',
    v_payload->'checkpointReceipts' || jsonb_build_array(jsonb_build_object(
      'stepId', 'check-1',
      'receiptId', '85555555-5555-4555-8555-555555555556',
      'questionRef', jsonb_build_object('questionId', 'check-1', 'revision', 1, 'sourceVersion', 'v1'),
      'selected', jsonb_build_array('a'),
      'answeredAt', '2026-11-20T00:06:00Z',
      'durationMs', 1300
    )));
  v_revisit := jsonb_set(v_revisit, '{activeFinal}', jsonb_build_object(
    'sessionId', '86666666-6666-4666-8666-666666666666',
    'startedAt', '2026-11-20T00:06:00Z',
    'position', 0,
    'questionOrder', v_order,
    'responses', '{}'::jsonb
  ));
  v_revisit := jsonb_set(jsonb_set(v_revisit, '{resumeStage}', '"final"'::jsonb), '{resumeStepId}', 'null'::jsonb);
  perform public.import_fundamentals_unit(0, v_revisit_manifest, 'import-unit:v1', v_revisit);
  if not exists (select 1 from public.migration_items where manifest_id = v_revisit_manifest)
    or public.load_fundamentals_snapshot('import-unit', 'v1', 0)->'progress'->>'activeFinalSessionId'
      is distinct from '86666666-6666-4666-8666-666666666666' then
    raise exception 'revisited checkpoint and active final import was not retained';
  end if;
  perform public.begin_migration(
    0, v_second_manifest, 'fundamentals-progress-local-storage', 1,
    repeat('b', 64), 1
  );
  v_conflict := jsonb_set(v_payload, '{activeFinal}', jsonb_build_object(
    'sessionId', '87777777-7777-4777-8777-777777777777',
    'startedAt', '2026-11-20T01:00:00Z',
    'position', 0,
    'questionOrder', v_order,
    'responses', '{}'::jsonb
  ));
  v_conflict := jsonb_set(v_conflict, '{submittedFinals}', '[]'::jsonb);
  v_conflict := jsonb_set(v_conflict, '{resumeStage}', '"final"'::jsonb);
  begin
    perform public.import_fundamentals_unit(0, v_second_manifest, 'import-unit:v1', v_conflict);
    raise exception 'conflicting active final was accepted';
  exception when sqlstate 'PT412' then null;
  end;
  perform public.begin_migration(
    0, v_invalid_manifest, 'profile-local-storage', 1, repeat('c', 64), 1
  );
  begin
    perform public.import_fundamentals_unit(0, v_invalid_manifest, 'import-unit:v1', v_payload);
    raise exception 'wrong manifest source was accepted';
  exception when sqlstate '22023' then null;
  end;
  perform public.begin_migration(
    0, v_infinite_manifest, 'fundamentals-progress-local-storage', 1, repeat('d', 64), 1
  );
  begin
    perform public.import_fundamentals_unit(
      0, v_infinite_manifest, 'import-unit:v1',
      jsonb_set(v_payload, '{checkpointReceipts,0,answeredAt}', '"infinity"'::jsonb)
    );
    raise exception 'infinite checkpoint timestamp was accepted';
  exception when sqlstate '22023' then null;
  end;
end $test$;
