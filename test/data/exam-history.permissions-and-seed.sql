begin;

do $test$
begin
  if has_function_privilege('anon', 'public.load_latest_submitted_exam_v2(text,bigint)', 'EXECUTE')
    or not has_function_privilege('authenticated', 'public.load_latest_submitted_exam_v2(text,bigint)', 'EXECUTE') then
    raise exception 'exam history read RPC permissions are incorrect';
  end if;
  if has_function_privilege('anon', 'public.load_course_history_v2(text[],text,bigint)', 'EXECUTE')
    or not has_function_privilege('authenticated', 'public.load_course_history_v2(text[],text,bigint)', 'EXECUTE') then
    raise exception 'course history read RPC permissions are incorrect';
  end if;
  if not exists (
    select 1 from pg_indexes
    where schemaname = 'public' and indexname = 'exam_sessions_user_cert_submitted_idx'
  ) or not exists (
    select 1 from pg_indexes
    where schemaname = 'public' and indexname = 'learning_events_user_cert_exam_answered_idx'
  ) then
    raise exception 'exam history read indexes are missing';
  end if;
end $test$;

set local role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'user_a', 'role', 'authenticated')::text, true);
select public.initialize_learning_state();
reset role;

-- 一般sessionと、日時を持たない旧移行sessionを同一資格へ作る。
insert into public.exam_sessions (
  user_id, exam_id, start_hash, certification_id, source_version, question_order,
  legacy_import, started_at, deadline_at, position, state, submitted_at,
  submitted_received_at, submission_hash, presentation
) values
  (
    :'user_a', '60000000-0000-4000-8000-000000000010', extensions.digest('exam-modern', 'sha256'),
    'saa-c03', 'mock-v1', jsonb_build_array(jsonb_build_object('question_id', 'exam-modern', 'question_revision', 1)),
    false, '2026-12-10T00:00:00Z', '2026-12-10T01:00:00Z', 0, 'submitted',
    '2026-12-10T00:30:00Z', '2026-12-10T00:30:01Z', extensions.digest('submit-modern', 'sha256'),
    jsonb_build_object('choiceOrders', jsonb_build_object())
  ),
  (
    :'user_a', '60000000-0000-4000-8000-000000000001', extensions.digest('exam-legacy-1', 'sha256'),
    'saa-c03', 'mock-v0', jsonb_build_array(jsonb_build_object('question_id', 'exam-legacy-1', 'question_revision', 1)),
    true, null, null, 0, 'submitted', null, null, extensions.digest('submit-legacy-1', 'sha256'),
    jsonb_build_object('choiceOrders', jsonb_build_object())
  ),
  (
    :'user_a', '60000000-0000-4000-8000-000000000002', extensions.digest('exam-legacy-2', 'sha256'),
    'saa-c03', 'mock-v0', jsonb_build_array(jsonb_build_object('question_id', 'exam-legacy-2', 'question_revision', 1)),
    true, null, null, 0, 'submitted', null, null, extensions.digest('submit-legacy-2', 'sha256'),
    jsonb_build_object('choiceOrders', jsonb_build_object())
  );

insert into public.learning_events (
  user_id, event_id, payload_hash, schema_version, certification_id, question_id,
  question_revision, source_version, category, mode, exam_id, answered_at,
  selected, correct, is_correct, duration_ms, attempt_number, prior_incorrect_count,
  review_correct, reward
) values
  (
    :'user_a', '61000000-0000-4000-8000-000000000010', extensions.digest('event-modern', 'sha256'),
    1, 'saa-c03', 'exam-modern', 1, 'mock-v1', 'security', 'exam',
    '60000000-0000-4000-8000-000000000010', '2026-12-10T00:20:00Z', '[]', '[]', false, 0, 1, 0, null, 0
  ),
  (
    :'user_a', '61000000-0000-4000-8000-000000000001', extensions.digest('event-legacy-1', 'sha256'),
    1, 'saa-c03', 'exam-legacy-1', 1, 'mock-v0', 'security', 'exam',
    '60000000-0000-4000-8000-000000000001', '2026-12-20T00:00:00Z', '[]', '[]', false, 0, 1, 0, null, 0
  ),
  (
    :'user_a', '61000000-0000-4000-8000-000000000002', extensions.digest('event-legacy-2', 'sha256'),
    1, 'saa-c03', 'exam-legacy-2', 1, 'mock-v0', 'security', 'exam',
    '60000000-0000-4000-8000-000000000002', '2026-12-20T00:00:00.0009Z', '[]', '[]', false, 0, 1, 0, null, 0
  );

insert into public.learning_events (
  user_id, event_id, payload_hash, schema_version, certification_id, question_id,
  question_revision, source_version, category, mode, answered_at, received_at,
  selected, correct, is_correct, duration_ms, attempt_number, prior_incorrect_count,
  review_correct, reward
) values
  (:'user_a', '61000000-0000-4000-8000-000000000021', extensions.digest('shared', 'sha256'),
   1, 'other-cert', 'exam-modern', 1, 'mock-v1', 'security', 'study', '2026-12-01',
   '2026-12-01', '[]', '[]', false, 0, 1, 0, null, 0),
  (:'user_a', '61000000-0000-4000-8000-000000000022', extensions.digest('unrelated', 'sha256'),
   1, 'other-cert', 'unrelated', 1, 'mock-v1', 'security', 'study', '2026-12-01',
   '2026-12-01', '[]', '[]', false, 0, 1, 0, null, 0);

set local role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'user_a', 'role', 'authenticated')::text, true);
