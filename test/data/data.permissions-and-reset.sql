
select public.append_learning_event(jsonb_build_object(
  'event_id', '10000000-0000-0000-0000-000000000020', 'schema_version', 1,
  'certification_id', 'saa-c03', 'question_id', 'weighted-study', 'question_revision', 2,
  'source_version', '2026-11', 'category', 'security', 'mode', 'study',
  'answered_at', '2026-01-02T14:59:59Z', 'selected', jsonb_build_array('B'), 'correct', jsonb_build_array('A'),
  'is_correct', false, 'duration_ms', 20, 'attempt_number', 1, 'prior_incorrect_count', 0, 'reward', 0
), 0);
select public.append_learning_event(jsonb_build_object(
  'event_id', '10000000-0000-0000-0000-000000000021', 'schema_version', 1,
  'certification_id', 'fundamentals', 'question_id', 'weighted-review', 'question_revision', 1,
  'source_version', '2026-11', 'category', 'fundamentals', 'mode', 'review',
  'answered_at', '2026-01-01T15:00:00Z', 'selected', jsonb_build_array('A'), 'correct', jsonb_build_array('A'),
  'is_correct', true, 'duration_ms', 30, 'attempt_number', 1, 'prior_incorrect_count', 0, 'review_correct', true, 'reward', 1
), 0);
select public.append_learning_event(jsonb_build_object(
  'event_id', '10000000-0000-0000-0000-000000000022', 'schema_version', 1,
  'certification_id', 'saa-c03', 'question_id', 'upper-exclusive', 'question_revision', 1,
  'source_version', '2026-11', 'category', 'security', 'mode', 'study',
  'answered_at', '2026-01-02T15:00:00Z', 'selected', jsonb_build_array('A'), 'correct', jsonb_build_array('A'),
  'is_correct', true, 'duration_ms', 40, 'attempt_number', 1, 'prior_incorrect_count', 0, 'reward', 1
), 0);
