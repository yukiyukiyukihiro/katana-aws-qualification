select public.complete_migration(0, '30000000-0000-0000-0000-000000000001');
select public.complete_migration(0, '30000000-0000-0000-0000-000000000001');

select public.begin_migration(0, '30000000-0000-0000-0000-000000000002', 'exam-draft-local-storage', 1, repeat('b', 64), 1);
do $$
declare original_deadline timestamptz := clock_timestamp() + interval '10 minutes'; imported_exam jsonb;
  original_selection timestamptz := clock_timestamp() - interval '1 minute'; v_ref jsonb; v_bad_exam text;
  v_submission jsonb; v_finalized timestamptz;
begin
  imported_exam := jsonb_build_object(
    'exam_id', '20000000-0000-0000-0000-000000000003', 'certification_id', 'saa-c03', 'source_version', '2026-11',
    'question_order', jsonb_build_array(jsonb_build_object('question_id', 'draft-1', 'question_revision', 1)),
    'started_at', clock_timestamp() - interval '10 minutes', 'deadline_at', original_deadline,
    'position', 0, 'state', 'draft'
  );
  for v_ref, v_bad_exam in
    select value, case ordinal
      when 1 then '20000000-0000-0000-0000-000000000007'
      when 2 then '20000000-0000-0000-0000-000000000008'
      else '20000000-0000-0000-0000-000000000009'
    end
    from jsonb_array_elements(jsonb_build_array(
      jsonb_build_object('question_id', 'draft-1'),
      jsonb_build_object('question_id', 'draft-1', 'question_revision', 2),
      jsonb_build_object('question_id', 'draft-1', 'question_revision', 1, 'extra', true)
    )) with ordinality as invalid_ref(value, ordinal)
  loop
    begin
      perform public.import_exam_session(0, '30000000-0000-0000-0000-000000000002', 'invalid-ref-' || v_bad_exam,
        jsonb_set(imported_exam, '{exam_id}', to_jsonb(v_bad_exam)), jsonb_build_array(jsonb_build_object(
          'question_ref', v_ref, 'selected', jsonb_build_array(), 'flagged', false, 'duration_ms', 0
        )), '[]');
      raise exception 'partial imported question ref unexpectedly permitted';
    exception when invalid_parameter_value then null;
    end;
  end loop;
  if exists (select 1 from public.exam_sessions where exam_id in (
    '20000000-0000-0000-0000-000000000007', '20000000-0000-0000-0000-000000000008', '20000000-0000-0000-0000-000000000009'
  )) or exists (select 1 from public.exam_responses where exam_id in (
    '20000000-0000-0000-0000-000000000007', '20000000-0000-0000-0000-000000000008', '20000000-0000-0000-0000-000000000009'
  )) or exists (select 1 from public.migration_items where source_row_id like 'invalid-ref-%') then
    raise exception 'invalid imported question ref did not roll back';
  end if;
  begin
    perform public.import_exam_session(0, '30000000-0000-0000-0000-000000000002', 'bad-draft',
      jsonb_set(imported_exam, '{exam_id}', '"20000000-0000-0000-0000-000000000006"'), jsonb_build_array(jsonb_build_object(
        'question_ref', jsonb_build_object('question_id', 'draft-1', 'question_revision', 1),
        'selected', jsonb_build_array('A'), 'flagged', false, 'duration_ms', 10
      )), '[]');
    raise exception 'untimed legacy answer accepted';
  exception when invalid_parameter_value then null;
  end;
  if exists (select 1 from public.exam_sessions where exam_id = '20000000-0000-0000-0000-000000000006')
    or exists (select 1 from public.migration_items where source_row_id = 'bad-draft') then
    raise exception 'invalid draft import did not roll back';
  end if;
  for v_ref in select jsonb_build_object(
    'question_ref', jsonb_build_object('question_id', 'draft-1', 'question_revision', 1),
    'selected', selection.value, 'flagged', false, 'duration_ms', 10, 'selected_at', original_selection
  ) from jsonb_array_elements('[["A"],["B"]]'::jsonb) as selection(value) loop
    begin
      perform public.import_exam_session(0, '30000000-0000-0000-0000-000000000002', 'duplicate-response',
        jsonb_set(imported_exam, '{exam_id}', '"20000000-0000-0000-0000-000000000010"'),
        jsonb_build_array(jsonb_set(v_ref, '{selected}', '["A"]'::jsonb), v_ref), '[]');
      raise exception 'duplicate imported response accepted';
    exception when invalid_parameter_value then null;
    end;
  end loop;
  begin
    perform public.import_exam_session(0, '30000000-0000-0000-0000-000000000002', 'null-responses',
      jsonb_set(imported_exam, '{exam_id}', '"20000000-0000-0000-0000-000000000010"'), null, '[]');
    raise exception 'SQL NULL imported responses accepted';
  exception when invalid_parameter_value then null;
  end;
  if exists (select 1 from public.exam_sessions where exam_id = '20000000-0000-0000-0000-000000000010')
    or exists (select 1 from public.exam_responses where exam_id = '20000000-0000-0000-0000-000000000010')
    or exists (select 1 from public.migration_items where source_row_id in ('duplicate-response', 'null-responses')) then
    raise exception 'duplicate or NULL response import did not roll back';
  end if;
  perform public.import_exam_session(0, '30000000-0000-0000-0000-000000000002', 'draft-1', imported_exam, jsonb_build_array(jsonb_build_object(
    'question_ref', jsonb_build_object('question_id', 'draft-1', 'question_revision', 1),
    'selected', jsonb_build_array('A'), 'flagged', false, 'duration_ms', 10, 'selected_at', original_selection
  )), '[]');
  perform public.import_exam_session(0, '30000000-0000-0000-0000-000000000002', 'draft-1', imported_exam, jsonb_build_array(jsonb_build_object(
    'question_ref', jsonb_build_object('question_id', 'draft-1', 'question_revision', 1),
    'selected', jsonb_build_array('A'), 'flagged', false, 'duration_ms', 10, 'selected_at', original_selection
  )), '[]');
  begin
    perform public.import_exam_session(0, '30000000-0000-0000-0000-000000000002', 'draft-1',
      jsonb_set(imported_exam, '{exam_id}', '"20000000-0000-0000-0000-000000000005"'), jsonb_build_array(jsonb_build_object(
        'question_ref', jsonb_build_object('question_id', 'draft-1', 'question_revision', 1),
        'selected', jsonb_build_array('A'), 'flagged', false, 'duration_ms', 10, 'selected_at', original_selection
      )), '[]');
    raise exception 'migration row accepted a different exam';
  exception when unique_violation then null;
  end;
  if (select deadline_at from public.exam_sessions where exam_id = '20000000-0000-0000-0000-000000000003')
      is distinct from original_deadline then raise exception 'imported draft deadline was changed'; end if;
  if exists (select 1 from public.exam_sessions where exam_id = '20000000-0000-0000-0000-000000000005') then
    raise exception 'migration row created a second exam';
  end if;
  begin
    perform public.append_learning_event(jsonb_build_object(
      'event_id', '10000000-0000-0000-0000-000000000031', 'schema_version', 1,
      'certification_id', 'saa-c03', 'question_id', 'exam-row-bypass', 'question_revision', 1,
      'source_version', '2026-11', 'category', 'security', 'mode', 'study',
      'answered_at', '2026-01-01T15:00:00Z', 'selected', jsonb_build_array(), 'correct', jsonb_build_array(),
      'is_correct', false, 'duration_ms', 0, 'attempt_number', 1, 'prior_incorrect_count', 0, 'reward', 0
    ), 0, '30000000-0000-0000-0000-000000000002', 'draft-1');
    raise exception 'exam migration row accepted an event';
  exception when unique_violation then null;
  end;
  if exists (select 1 from public.learning_events where event_id = '10000000-0000-0000-0000-000000000031') then
    raise exception 'exam migration row did not roll back the event';
  end if;
  select jsonb_build_array(jsonb_build_object(
    'event_id', '10000000-0000-0000-0000-000000000032', 'schema_version', 1,
    'certification_id', 'saa-c03', 'question_id', 'draft-1', 'question_revision', 1, 'source_version', '2026-11',
    'category', 'security', 'mode', 'exam', 'exam_id', response.exam_id,
    'answered_at', response.selected_at, 'selected_at', response.selected_at,
    'selected', response.selected, 'flagged', response.flagged, 'duration_ms', response.duration_ms,
    'correct', jsonb_build_array('A'), 'is_correct', true, 'attempt_number', 1,
    'prior_incorrect_count', 0, 'reward', 1
  )) into v_submission from public.exam_responses response where exam_id = '20000000-0000-0000-0000-000000000003';
  select public.finalize_exam_session('20000000-0000-0000-0000-000000000003', 0, 0, v_submission) into v_finalized;
  if v_finalized is null or not exists (
    select 1 from public.exam_sessions
    where exam_id = '20000000-0000-0000-0000-000000000003' and state = 'submitted' and deadline_at = original_deadline
  ) or not exists (
    select 1 from public.learning_events
    where event_id = '10000000-0000-0000-0000-000000000032' and answered_at = original_selection
  ) then raise exception 'imported complete draft did not finalize with its original timing'; end if;
end $$;
