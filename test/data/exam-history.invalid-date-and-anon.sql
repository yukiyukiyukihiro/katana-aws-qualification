do $test$
begin
  perform public.load_latest_submitted_exam_v2('saa-c03', 0);
  raise exception 'unknown submitted exam event source was accepted';
exception when sqlstate '22023' then
  if sqlerrm <> 'Unknown submitted exam event source.' then raise; end if;
end $test$;

reset role;
delete from public.learning_events where event_id = '61000000-0000-4000-8000-000000000099';
delete from public.exam_sessions where exam_id = '60000000-0000-4000-8000-000000000099';
insert into public.exam_sessions (
  user_id, exam_id, start_hash, certification_id, source_version, question_order,
  legacy_import, started_at, deadline_at, position, state, submission_hash
) values (
  :'user_a', '60000000-0000-4000-8000-000000000098', extensions.digest('exam-missing-date', 'sha256'),
  'saa-c03', 'mock-v0', jsonb_build_array(jsonb_build_object('question_id', 'exam-missing-date', 'question_revision', 1)),
  true, null, null, 0, 'submitted', extensions.digest('submit-missing-date', 'sha256')
);
set local role authenticated;
do $test$
begin
  perform public.load_latest_submitted_exam_v2('saa-c03', 0);
  raise exception 'submitted exam with unavailable chronology was accepted';
exception when sqlstate '22023' then
  if sqlerrm not like 'Submitted exam date unavailable:%' then raise; end if;
end $test$;

set local role anon;
do $test$
begin
  begin
    perform public.load_latest_submitted_exam_v2('saa-c03', 0);
    raise exception 'anonymous exam history read was accepted';
  exception when insufficient_privilege then null;
  end;
end $test$;

rollback;
