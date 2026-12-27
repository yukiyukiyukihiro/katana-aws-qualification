
do $test$
declare
  v_result record;
  v_history jsonb;
begin
  v_history := public.load_course_history_v2(array['exam-modern'], 'saa-c03', 0);
  if jsonb_array_length(v_history) <> 4
    or v_history->0->>'event_id' <> '61000000-0000-4000-8000-000000000021'
    or exists (select 1 from jsonb_array_elements(v_history) item where item->>'question_id' = 'unrelated')
    or exists (select 1 from jsonb_array_elements(v_history) item where item ? 'payload_hash') then
    raise exception 'course history scope, ordering, or projection is incorrect';
  end if;
  select * into v_result
  from public.load_latest_submitted_exam_v2('saa-c03', 0);
  if v_result.exam_id <> '60000000-0000-4000-8000-000000000001'
    or v_result.certification_id <> 'saa-c03'
    or v_result.state <> 'submitted'
    or v_result.deadline_at is not null
    or v_result.presentation is null
    or to_jsonb(v_result) ? 'start_hash'
    or to_jsonb(v_result) ? 'submission_hash' then
    raise exception 'latest submitted exam did not preserve legacy chronology or minimal row shape';
  end if;
end $test$;

do $test$
declare
  v_other record;
begin
  select * into v_other
  from public.load_latest_submitted_exam_v2('clf-c02', 0);
  if v_other.exam_id is not null then
    raise exception 'exam history read returned another certification';
  end if;
  begin
    perform public.load_latest_submitted_exam_v2('saa-c03', 1);
    raise exception 'stale learning generation was accepted';
  exception when sqlstate 'PT409' then null;
  end;
end $test$;

select set_config('request.jwt.claims', jsonb_build_object('sub', :'user_b', 'role', 'authenticated')::text, true);
select public.initialize_learning_state();
do $test$
begin
  if exists (select 1 from public.load_latest_submitted_exam_v2('saa-c03', 0)) then
    raise exception 'another user can read submitted exams';
  end if;
  if public.load_course_history_v2(array['exam-modern'], 'saa-c03', 0) <> '[]'::jsonb then
    raise exception 'another user can read course history';
  end if;
end $test$;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'user_a', 'role', 'authenticated')::text, true);

-- 旧日時候補がある場合、submitted sessionに属さないexam eventを拒否する。
reset role;
insert into public.exam_sessions (
  user_id, exam_id, start_hash, certification_id, source_version, question_order,
  legacy_import, started_at, deadline_at, position, state, submission_hash
) values (
  :'user_a', '60000000-0000-4000-8000-000000000099', extensions.digest('exam-draft', 'sha256'),
  'saa-c03', 'mock-v1', jsonb_build_array(jsonb_build_object('question_id', 'exam-draft', 'question_revision', 1)),
  false, '2026-12-20T00:00:00Z', '2026-12-20T01:00:00Z', 0, 'draft', null
);
insert into public.learning_events (
  user_id, event_id, payload_hash, schema_version, certification_id, question_id,
  question_revision, source_version, category, mode, exam_id, answered_at,
  selected, correct, is_correct, duration_ms, attempt_number, prior_incorrect_count,
  review_correct, reward
) values (
  :'user_a', '61000000-0000-4000-8000-000000000099', extensions.digest('event-unknown', 'sha256'),
  1, 'saa-c03', 'exam-draft', 1, 'mock-v1', 'security', 'exam',
  '60000000-0000-4000-8000-000000000099', '2026-12-20T00:10:00Z', '[]', '[]', false, 0, 1, 0, null, 0
);
set local role authenticated;
