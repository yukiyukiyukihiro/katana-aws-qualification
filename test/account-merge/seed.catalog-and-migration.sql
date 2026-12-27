do $seed$
declare
  v_user_id uuid := '__SEED_USER_ID__';
  v_settings jsonb := '__DASHBOARD_SETTINGS__';
  v_generation bigint;
  v_manifest_id uuid;
  v_started_manifest_id uuid;
  v_exam_id uuid := gen_random_uuid();
  v_imported_exam_id uuid := gen_random_uuid();
  v_question jsonb := jsonb_build_object('question_id', 'migration-seed-exam', 'question_revision', 1);
  v_catalog public.published_fundamentals_catalogs%rowtype;
  v_catalog_digest bytea;
  v_latest_version text;
  v_old_version text;
  v_entry jsonb;
  v_snapshot jsonb;
  v_revision bigint := 0;
  v_final_session_id uuid;
  v_old_final_session_id uuid;
  v_final_order jsonb;
  v_final_question jsonb;
  v_final_position integer;
  v_final_revision bigint;
  v_table text;
  v_present boolean;
  v_phase text := 'catalog-inventory';
begin
  if (select count(*) from public.published_fundamentals_catalogs) <> 18 then
    raise exception 'expected the existing 18 catalogs';
  end if;
  select extensions.digest(jsonb_agg(to_jsonb(c) order by unit_id, content_version)::text, 'sha256')
    into v_catalog_digest from public.published_fundamentals_catalogs c;
  select * into strict v_catalog from public.published_fundamentals_catalogs
    where unit_id = 'fundamentals.cloud-concepts'
    order by published_at desc, content_version desc limit 1;
  v_latest_version := v_catalog.content_version;
  if (select count(*) from public.published_fundamentals_catalogs
    where unit_id = v_catalog.unit_id) <> 2 then
    raise exception 'expected two existing cloud concepts versions';
  end if;
  select content_version into strict v_old_version from public.published_fundamentals_catalogs
    where unit_id = v_catalog.unit_id and content_version <> v_latest_version;

  -- 既存RPCの入力検査を通す移行fixtureであり、SSO所有証明は代用しない。
  perform set_config('request.jwt.claims', jsonb_build_object(
    'sub', v_user_id, 'role', 'authenticated'
  )::text, true);
  v_phase := 'learning-state';
  v_generation := public.initialize_learning_state();
  v_phase := 'completed-manifest';
  v_manifest_id := public.begin_migration(v_generation, gen_random_uuid(),
    'history-local-storage', 1, repeat('a', 64), 1);
  perform public.append_learning_event(jsonb_build_object(
    'event_id', gen_random_uuid(), 'schema_version', 1,
    'certification_id', 'saa-c03', 'question_id', 'migration-seed-study',
    'question_revision', 1, 'source_version', 'migration-fixture-v1', 'category', 'security',
    'mode', 'study', 'answered_at', '2026-01-01T15:00:00Z',
    'selected', jsonb_build_array('A'), 'correct', jsonb_build_array('A'),
    'is_correct', true, 'duration_ms', 25, 'attempt_number', 1,
    'prior_incorrect_count', 0, 'reward', 1
  ), v_generation, v_manifest_id, 'migration-seed-row');
  perform public.complete_migration(v_generation, v_manifest_id);
  v_phase := 'exam-draft';
  perform public.start_exam_session(v_exam_id, 'saa-c03', 'migration-fixture-v1',
    jsonb_build_array(v_question), 60000, v_generation);
  perform public.save_exam_response_confirmed(v_exam_id, v_generation, 0, 0, 0,
    v_question, jsonb_build_array('A'), true, 10, true);
  v_phase := 'exam-submitted-import';
  v_started_manifest_id := public.begin_migration(v_generation, gen_random_uuid(),
    'history-local-storage', 1, repeat('b', 64), 2);
  perform public.import_exam_session(v_generation, v_started_manifest_id,
    'migration-seed-submitted-exam', jsonb_build_object(
      'exam_id', v_imported_exam_id, 'certification_id', 'saa-c03',
      'source_version', 'migration-fixture-v1', 'question_order', jsonb_build_array(v_question),
      'legacy_import', true, 'state', 'submitted', 'position', 0,
      'started_at', null, 'deadline_at', null, 'submitted_at', null
    ), '[]'::jsonb, jsonb_build_array(jsonb_build_object(
      'event_id', gen_random_uuid(), 'schema_version', 1,
      'certification_id', 'saa-c03', 'question_id', 'migration-seed-exam',
      'question_revision', 1, 'source_version', 'migration-fixture-v1', 'category', 'security',
      'mode', 'exam', 'exam_id', v_imported_exam_id, 'answered_at', '2026-01-01T16:00:00Z',
      'selected', jsonb_build_array('A'), 'correct', jsonb_build_array('A'),
      'is_correct', true, 'duration_ms', 50, 'attempt_number', 1,
      'prior_incorrect_count', 0, 'reward', 1
    )));
  v_phase := 'roadmap-profile';
  perform public.replace_roadmap_profile(jsonb_build_array('saa-c03'),
    jsonb_build_object('migration-seed-assessment', 2), v_generation, 0);

  for v_catalog in select * from public.published_fundamentals_catalogs
    where unit_id = 'fundamentals.cloud-concepts'
    order by published_at desc, content_version desc
  loop
    v_phase := case when v_catalog.content_version = v_latest_version
      then 'latest-unit-steps' else 'legacy-unit-steps' end;
    v_revision := 0;
    for v_entry in select entry.value from jsonb_array_elements(v_catalog.plan) entry(value)
      where coalesce((entry.value->>'required')::boolean, false)
      order by (entry.value->>'position')::integer
    loop
