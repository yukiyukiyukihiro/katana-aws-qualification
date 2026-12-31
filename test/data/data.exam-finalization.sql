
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
