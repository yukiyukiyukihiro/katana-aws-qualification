
do $$
declare summary jsonb;
begin
  select public.learning_summary('2026-01-01T15:00:00Z', '2026-01-02T15:00:00Z', array['study'], 'Asia/Tokyo') into summary;
  if summary #>> '{total,answered}' <> '2' or summary #>> '{total,accuracy}' <> '0.50000000000000000000'
    or summary #>> '{daily,0,date}' <> '2026-01-02' then
    raise exception 'summary timezone or denominator is wrong: %', summary;
  end if;
  select public.learning_summary('2026-01-01T15:00:00Z', '2026-01-02T15:00:00Z', array['study', 'review'], 'Asia/Tokyo') into summary;
  if summary #>> '{total,answered}' <> '3' or summary #>> '{total,correct}' <> '2' then
    raise exception 'summary mode denominator is wrong: %', summary;
  end if;
  select public.learning_summary('2026-01-01T15:00:00Z', '2026-01-02T15:00:00Z', array['study', 'review'], 'Asia/Tokyo', 'fundamentals') into summary;
  if summary #>> '{total,answered}' <> '1' or summary #>> '{total,correct}' <> '1' then
    raise exception 'summary certification filter is wrong: %', summary;
  end if;
  select public.learning_summary('2026-02-01T00:00:00Z', '2026-02-02T00:00:00Z', array['study'], 'UTC') into summary;
  if summary #>> '{total,accuracy}' is not null or summary #>> '{total,meanDurationMs}' is not null then
    raise exception 'zero summary must be null: %', summary;
  end if;
end $$;

do $$
declare table_name text;
begin
  foreach table_name in array array['learning_state', 'learning_events', 'exam_sessions', 'exam_responses',
    'earned_certifications', 'assessment_answers', 'migration_manifests', 'migration_items', 'roadmap_profiles'] loop
    begin
      execute format('update public.%I set user_id = user_id where false', table_name);
      raise exception 'direct update unexpectedly permitted on %', table_name;
    exception when insufficient_privilege then null;
    end;
    begin
      execute format('delete from public.%I where false', table_name);
      raise exception 'direct delete unexpectedly permitted on %', table_name;
    exception when insufficient_privilege then null;
    end;
  end loop;
end $$;

select set_config('request.jwt.claims', jsonb_build_object('sub', :'user_b', 'role', 'authenticated')::text, true);
do $$
declare table_name text; v_exists boolean;
begin
  foreach table_name in array array['learning_state', 'learning_events', 'exam_sessions', 'exam_responses',
    'earned_certifications', 'assessment_answers', 'migration_manifests', 'migration_items', 'roadmap_profiles'] loop
    execute format('select exists (select 1 from public.%I)', table_name) into v_exists;
    if v_exists then raise exception 'cross-user RLS read from %', table_name; end if;
  end loop;
end $$;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'user_a', 'role', 'authenticated')::text, true);
select public.reset_my_learning_data(0);
do $$
begin
  perform public.append_learning_event(jsonb_build_object(
    'event_id', '10000000-0000-0000-0000-000000000010', 'schema_version', 1,
    'certification_id', 'saa-c03', 'question_id', 'stale', 'question_revision', 1,
    'source_version', '2026-11', 'category', 'security', 'mode', 'study',
    'answered_at', '2026-01-01T15:00:00Z', 'selected', '[]', 'correct', '[]',
    'is_correct', false, 'duration_ms', 0, 'attempt_number', 1, 'prior_incorrect_count', 0, 'reward', 0
  ), 0);
  raise exception 'pre-reset generation unexpectedly permitted';
exception when SQLSTATE 'PT409' then null;
end $$;
set local role anon;
do $$
declare table_name text;
begin
  foreach table_name in array array['learning_state', 'learning_events', 'exam_sessions', 'exam_responses',
    'earned_certifications', 'assessment_answers', 'migration_manifests', 'migration_items', 'roadmap_profiles'] loop
    begin
      execute format('select 1 from public.%I limit 1', table_name);
      raise exception 'anon select unexpectedly permitted on %', table_name;
    exception when insufficient_privilege then null;
    end;
  end loop;
  begin
    perform public.load_roadmap_profile_snapshot();
    raise exception 'anon profile snapshot unexpectedly permitted';
  exception when insufficient_privilege then null;
  end;
  perform public.append_learning_event('{}', 0);
  raise exception 'anon RPC unexpectedly permitted';
exception when insufficient_privilege then null;
end $$;
rollback;
