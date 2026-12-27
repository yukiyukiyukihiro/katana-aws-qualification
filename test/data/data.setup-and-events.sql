begin;
set local role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'user_a', 'role', 'authenticated')::text, true);
select public.initialize_learning_state();
select public.begin_migration(0, '30000000-0000-0000-0000-000000000009', 'wrong-index-local-storage', 1, repeat('9', 64), 0);
select public.complete_migration(0, '30000000-0000-0000-0000-000000000009');

do $$
begin
  insert into public.learning_events (user_id, event_id) values ('00000000-0000-0000-0000-000000000000', '10000000-0000-0000-0000-000000000099');
  raise exception 'direct event write unexpectedly permitted';
exception when insufficient_privilege then null;
end $$;

select public.append_learning_event(jsonb_build_object(
  'event_id', '10000000-0000-0000-0000-000000000001', 'schema_version', 1,
  'certification_id', 'saa-c03', 'question_id', 'event-1', 'question_revision', 1,
  'source_version', '2026-11', 'category', 'security', 'mode', 'study',
  'answered_at', '2026-01-01T15:00:00Z', 'selected', jsonb_build_array('A'), 'correct', jsonb_build_array('A'),
  'is_correct', true, 'duration_ms', 10, 'attempt_number', 1, 'prior_incorrect_count', 0, 'reward', 1
), 0);
select public.append_learning_event(jsonb_build_object(
  'event_id', '10000000-0000-0000-0000-000000000001', 'schema_version', 1,
  'certification_id', 'saa-c03', 'question_id', 'event-1', 'question_revision', 1,
  'source_version', '2026-11', 'category', 'security', 'mode', 'study',
  'answered_at', '2026-01-01T15:00:00Z', 'selected', jsonb_build_array('A'), 'correct', jsonb_build_array('A'),
  'is_correct', true, 'duration_ms', 10, 'attempt_number', 1, 'prior_incorrect_count', 0, 'reward', 1
), 0);
do $$
begin
  perform public.append_learning_event(jsonb_build_object(
    'event_id', '10000000-0000-0000-0000-000000000001', 'schema_version', 1,
    'certification_id', 'saa-c03', 'question_id', 'event-1', 'question_revision', 1,
    'source_version', '2026-11', 'category', 'security', 'mode', 'study',
    'answered_at', '2026-01-01T15:00:00Z', 'selected', jsonb_build_array('A'), 'correct', jsonb_build_array('A'),
    'is_correct', true, 'duration_ms', 11, 'attempt_number', 1, 'prior_incorrect_count', 0, 'reward', 1
  ), 0);
  raise exception 'event collision unexpectedly permitted';
exception when unique_violation then null;
end $$;

select public.replace_roadmap_profile(jsonb_build_array('saa-c03'), jsonb_build_object('assessment-1', 1), 0, 0);
do $$
declare snapshot record;
begin
  select * into snapshot from public.load_roadmap_profile_snapshot();
  if snapshot.earned <> jsonb_build_array('saa-c03') or snapshot.answers <> jsonb_build_object('assessment-1', 1)
    or snapshot.revision <> 1 then
    raise exception 'profile snapshot is not a consistent saved profile';
  end if;
end $$;
do $$
begin
  perform public.replace_roadmap_profile('[]', '{}', 0, 0);
  raise exception 'stale profile unexpectedly permitted';
exception when sqlstate 'PT412' then null;
end $$;
do $$
begin
  begin
    perform public.replace_roadmap_profile(null, jsonb_build_object('assessment-1', 1), 0, 1);
    raise exception 'null earned profile unexpectedly permitted';
  exception when invalid_parameter_value then null;
  end;
  begin
    perform public.replace_roadmap_profile(jsonb_build_array('saa-c03'), null, 0, 1);
    raise exception 'null answers profile unexpectedly permitted';
  exception when invalid_parameter_value then null;
  end;
  if not exists (select 1 from public.earned_certifications where certification_id = 'saa-c03')
    or not exists (select 1 from public.assessment_answers where assessment_id = 'assessment-1' and answer = 1)
    or (select revision from public.roadmap_profiles) <> 1 then
    raise exception 'null profile input changed saved profile';
  end if;
end $$;

select public.begin_migration(0, '30000000-0000-0000-0000-000000000003', 'profile-local-storage', 1, repeat('d', 64), 1);
do $$
declare imported_revision bigint; retried_revision bigint;
begin
  select public.import_roadmap_profile(0, '30000000-0000-0000-0000-000000000003', 'profile-import', 1,
    jsonb_build_array('imported-cert'), jsonb_build_object('imported-assessment', 2)) into imported_revision;
  if imported_revision <> 2 then raise exception 'profile import did not advance revision'; end if;
  perform public.replace_roadmap_profile(jsonb_build_array('realtime-cert'), jsonb_build_object('realtime-assessment', 3), 0, 2);
  select public.import_roadmap_profile(0, '30000000-0000-0000-0000-000000000003', 'profile-import', 1,
    jsonb_build_array('imported-cert'), jsonb_build_object('imported-assessment', 2)) into retried_revision;
  if retried_revision <> 3 then raise exception 'same-revision profile retry changed state'; end if;
  select public.import_roadmap_profile(0, '30000000-0000-0000-0000-000000000003', 'profile-import', 3,
    jsonb_build_array('imported-cert'), jsonb_build_object('imported-assessment', 2)) into retried_revision;
  if retried_revision <> 3 or not exists (
    select 1 from public.earned_certifications where certification_id = 'realtime-cert'
  ) or exists (select 1 from public.earned_certifications where certification_id = 'imported-cert') then
    raise exception 'profile import retry overwrote a realtime update';
  end if;
  begin
    perform public.import_roadmap_profile(0, '30000000-0000-0000-0000-000000000003', 'profile-import', 1,
      jsonb_build_array('different-cert'), jsonb_build_object('different-assessment', 4));
    raise exception 'profile migration row accepted a different payload';
  exception when unique_violation then null;
  end;
end $$;
select public.begin_migration(0, '30000000-0000-0000-0000-000000000004', 'profile-local-storage', 1, repeat('e', 64), 1);
do $$
begin
  begin
    perform public.import_roadmap_profile(0, '30000000-0000-0000-0000-000000000004', 'profile-failure', 0,
      jsonb_build_array('failed-cert'), jsonb_build_object('failed-assessment', 5));
    raise exception 'stale profile import unexpectedly permitted';
  exception when sqlstate 'PT412' then null;
  end;
  if exists (
    select 1 from public.migration_items
    where manifest_id = '30000000-0000-0000-0000-000000000004' and source_row_id = 'profile-failure'
  ) or exists (select 1 from public.earned_certifications where certification_id = 'failed-cert') then
    raise exception 'failed profile import did not roll back';
  end if;
end $$;

select public.start_exam_session('20000000-0000-0000-0000-000000000001', 'saa-c03', '2026-11',
  jsonb_build_array(jsonb_build_object('question_id', 'exam-1', 'question_revision', 1)), 60000, 0);
reset role;
update public.exam_sessions set started_at = clock_timestamp() - interval '2 seconds', deadline_at = clock_timestamp() - interval '1 second'
  where exam_id = '20000000-0000-0000-0000-000000000001';
set local role authenticated;
do $$
begin
  perform public.save_exam_response('20000000-0000-0000-0000-000000000001', 0, 0, 0,
    jsonb_build_object('question_id', 'exam-1', 'question_revision', 1), '[]', false, 0, null);
  raise exception 'expired exam save unexpectedly permitted';
exception when invalid_parameter_value then null;
end $$;

select public.start_exam_session('20000000-0000-0000-0000-000000000002', 'saa-c03', '2026-11',
  jsonb_build_array(jsonb_build_object('question_id', 'exam-1', 'question_revision', 1)), 60000, 0);
select public.save_exam_response('20000000-0000-0000-0000-000000000002', 0, 0, 0,
  jsonb_build_object('question_id', 'exam-1', 'question_revision', 1), jsonb_build_array('A'), false, 10, clock_timestamp());
do $$
begin
  perform public.save_exam_response('20000000-0000-0000-0000-000000000002', 0, null, 0,
    jsonb_build_object('question_id', 'exam-1', 'question_revision', 1), jsonb_build_array('A'), false, 10, clock_timestamp());
  raise exception 'null expected exam revision unexpectedly permitted';
exception when sqlstate 'PT412' then null;
end $$;
do $$
declare submission jsonb; first_submission timestamptz; retry_submission timestamptz;
begin
  select jsonb_build_array(jsonb_build_object(
    'event_id', '10000000-0000-0000-0000-000000000002', 'schema_version', 1,
    'certification_id', 'saa-c03', 'question_id', 'exam-1', 'question_revision', 1, 'source_version', 'question-2026-10',
    'category', 'security', 'mode', 'exam', 'exam_id', '20000000-0000-0000-0000-000000000002',
    'answered_at', response.selected_at, 'selected_at', response.selected_at, 'selected', response.selected, 'flagged', response.flagged, 'correct', jsonb_build_array('A'),
    'is_correct', true, 'duration_ms', response.duration_ms, 'attempt_number', 1, 'prior_incorrect_count', 0, 'reward', 1
  )) into submission from public.exam_responses response
    where response.exam_id = '20000000-0000-0000-0000-000000000002';
  begin
    perform public.finalize_exam_session('20000000-0000-0000-0000-000000000002', 0, null, submission);
    raise exception 'null expected finalization revision unexpectedly permitted';
  exception when sqlstate 'PT412' then null;
  end;
  select public.finalize_exam_session('20000000-0000-0000-0000-000000000002', 0, 1, submission) into first_submission;
  select public.finalize_exam_session('20000000-0000-0000-0000-000000000002', 0, 1, submission) into retry_submission;
  if first_submission is distinct from retry_submission then raise exception 'identical submission was not idempotent'; end if;
  begin
    perform public.finalize_exam_session('20000000-0000-0000-0000-000000000002', 0, 1, jsonb_set(submission, '{0,duration_ms}', '11'));
    raise exception 'changed exam submission unexpectedly permitted';
  exception when unique_violation then null;
  end;
end $$;

select public.start_exam_session('20000000-0000-0000-0000-000000000004', 'saa-c03', '2026-11',
  jsonb_build_array(
    jsonb_build_object('question_id', 'expired-finalize', 'question_revision', 1),
    jsonb_build_object('question_id', 'expired-flagged', 'question_revision', 1),
    jsonb_build_object('question_id', 'expired-unanswered', 'question_revision', 1)
  ), 60000, 0);
select public.save_exam_response('20000000-0000-0000-0000-000000000004', 0, 0, 0,
  jsonb_build_object('question_id', 'expired-finalize', 'question_revision', 1), jsonb_build_array('A'), true, 10, clock_timestamp());
select public.save_exam_response('20000000-0000-0000-0000-000000000004', 0, 1, 1,
  jsonb_build_object('question_id', 'expired-flagged', 'question_revision', 1), jsonb_build_array(), true, 0, null);
reset role;
update public.exam_sessions set started_at = clock_timestamp() - interval '2 seconds', deadline_at = clock_timestamp() - interval '1 second'
  where exam_id = '20000000-0000-0000-0000-000000000004';
update public.exam_responses response set selected_at = case when response.selected_at is null then null else session.deadline_at - interval '1 second' end,
  updated_at = session.deadline_at - interval '1 second'
  from public.exam_sessions session
  where response.exam_id = session.exam_id and session.exam_id = '20000000-0000-0000-0000-000000000004';
set local role authenticated;
