do $$
declare submission jsonb; effective_submission timestamptz;
begin
  select jsonb_build_array(
    jsonb_build_object(
      'event_id', '10000000-0000-0000-0000-000000000004', 'schema_version', 1,
      'certification_id', 'saa-c03', 'question_id', 'expired-finalize', 'question_revision', 1, 'source_version', 'question-2026-10',
      'category', 'security', 'mode', 'exam', 'exam_id', '20000000-0000-0000-0000-000000000004',
      'answered_at', response.selected_at, 'selected_at', response.selected_at, 'selected', response.selected, 'flagged', response.flagged,
      'correct', jsonb_build_array('A'), 'is_correct', true, 'duration_ms', response.duration_ms,
      'attempt_number', 1, 'prior_incorrect_count', 0, 'reward', 1
    ), jsonb_build_object(
      'event_id', '10000000-0000-0000-0000-000000000005', 'schema_version', 1,
      'certification_id', 'saa-c03', 'question_id', 'expired-flagged', 'question_revision', 1, 'source_version', 'question-2026-10',
      'category', 'security', 'mode', 'exam', 'exam_id', '20000000-0000-0000-0000-000000000004',
      'answered_at', clock_timestamp(), 'selected_at', null, 'selected', jsonb_build_array(), 'flagged', true,
      'correct', jsonb_build_array('A'), 'is_correct', false, 'duration_ms', 0,
      'attempt_number', 1, 'prior_incorrect_count', 0, 'reward', 0
    ), jsonb_build_object(
      'event_id', '10000000-0000-0000-0000-000000000006', 'schema_version', 1,
      'certification_id', 'saa-c03', 'question_id', 'expired-unanswered', 'question_revision', 1, 'source_version', 'question-2026-10',
      'category', 'security', 'mode', 'exam', 'exam_id', '20000000-0000-0000-0000-000000000004',
      'answered_at', clock_timestamp(), 'selected_at', null, 'selected', jsonb_build_array(), 'flagged', false,
      'correct', jsonb_build_array('A'), 'is_correct', false, 'duration_ms', 0,
      'attempt_number', 1, 'prior_incorrect_count', 0, 'reward', 0
    )
  ) into submission from public.exam_responses response join public.exam_sessions session using (exam_id)
    where response.exam_id = '20000000-0000-0000-0000-000000000004';
  begin
    perform public.finalize_exam_session('20000000-0000-0000-0000-000000000004', 0, 2,
      jsonb_set(submission, '{0,selected}', jsonb_build_array('B')));
    raise exception 'expired exam accepted an unstored selection';
  exception when invalid_parameter_value then null;
  end;
  begin
    perform public.finalize_exam_session('20000000-0000-0000-0000-000000000004', 0, 2,
      jsonb_set(submission, '{0,flagged}', 'false'));
    raise exception 'expired exam accepted an unstored flag';
  exception when invalid_parameter_value then null;
  end;
  begin
    perform public.finalize_exam_session('20000000-0000-0000-0000-000000000004', 0, 2,
      jsonb_set(submission, '{0,selected_at}', to_jsonb(clock_timestamp()::text)));
    raise exception 'expired exam accepted an unstored selection time';
  exception when invalid_parameter_value then null;
  end;
  select public.finalize_exam_session('20000000-0000-0000-0000-000000000004', 0, 2, submission) into effective_submission;
  if not exists (
    select 1 from public.exam_sessions
    where exam_id = '20000000-0000-0000-0000-000000000004' and submitted_at = deadline_at
      and submitted_at = effective_submission and submitted_received_at > deadline_at
      and 2 = (select count(*) from public.learning_events event
        where event.event_id in ('10000000-0000-0000-0000-000000000005', '10000000-0000-0000-0000-000000000006')
          and event.answered_at = deadline_at)
  ) then raise exception 'expired exam did not preserve its effective deadline and received time'; end if;
end $$;

select public.begin_migration(0, '30000000-0000-0000-0000-000000000001', 'profile-local-storage', 1, repeat('a', 64), 2);
select public.accept_migration_row(0, '30000000-0000-0000-0000-000000000001', 'profile');
select public.reject_migration_row(0, '30000000-0000-0000-0000-000000000001', 'corrupt', 'invalid-json');
do $$
begin
  begin
    perform public.append_learning_event(jsonb_build_object(
      'event_id', '10000000-0000-0000-0000-000000000030', 'schema_version', 1,
      'certification_id', 'saa-c03', 'question_id', 'profile-row-bypass', 'question_revision', 1,
      'source_version', '2026-11', 'category', 'security', 'mode', 'study',
      'answered_at', '2026-01-01T15:00:00Z', 'selected', jsonb_build_array(), 'correct', jsonb_build_array(),
      'is_correct', false, 'duration_ms', 0, 'attempt_number', 1, 'prior_incorrect_count', 0, 'reward', 0
    ), 0, '30000000-0000-0000-0000-000000000001', 'profile');
    raise exception 'profile migration row accepted an event';
  exception when unique_violation then null;
  end;
  if exists (select 1 from public.learning_events where event_id = '10000000-0000-0000-0000-000000000030') then
    raise exception 'profile migration row did not roll back the event';
  end if;
end $$;
