-- 専用の統合DBに、通常演習と単元別の履歴が混在する状態を作る。
-- 実行時間はマシンによって変わるため、実際に選ばれた索引と結果を検査する。
begin;

create temporary table history_units on commit drop as
  with versions as (
    select unit_id, content_version, content_hash,
      row_number() over (partition by unit_id order by content_version) as edition,
      count(*) over (partition by unit_id) as editions
    from public.published_fundamentals_catalogs
  )
  select row_number() over (order by unit_id, edition) - 1 as n,
    unit_id, content_version, content_hash
  from versions where editions >= 2 and edition <= 2
  order by unit_id, edition limit 24;

insert into auth.users(id, email)
  select md5('history-plan-' || u)::uuid, 'history-plan-' || u || '@example.invalid'
    from generate_series(1, 20) u;

insert into public.learning_events (
  user_id, event_id, payload_hash, schema_version, certification_id, question_id, question_revision,
  source_version, category, mode, answered_at, selected, correct, is_correct, duration_ms,
  attempt_number, prior_incorrect_count, reward, learning_context
)
select md5('history-plan-' || u)::uuid, md5('event-' || i)::uuid, content_hash, 1,
  case when i % 4 = 0 then 'fundamentals' else 'CLF-C02' end, 'question-' || (i % 480), 1,
  content_version, 'test', 'study', now() - i * interval '1 minute', '[0]', '[0]', true, 1000, 1, 0, 1,
  case when i % 4 = 0 then jsonb_build_object(
    'kind', 'lesson-checkpoint', 'unitId', unit_id, 'contentVersion', content_version
  ) end
from generate_series(1, 2400) i cross join generate_series(1, 20) u
join history_units on n = ((i / 4) + u) % 24 order by i, u;

insert into public.fundamentals_final_sessions (
  user_id, session_id, unit_id, content_version, catalog_hash, start_hash, question_order,
  state, score, required_score, passed, submitted_at, submitted_received_at, submission_hash
)
select md5('history-plan-' || u)::uuid, md5('final-' || i)::uuid, unit_id, content_version,
  content_hash, content_hash, '[]', 'submitted', 10, 9, true, now(), now(), content_hash
from generate_series(1, 120) i cross join generate_series(1, 20) u
join history_units on n = (i + u) % 24 order by i, u;

analyze public.learning_events;
analyze public.fundamentals_final_sessions;

do $$
declare
  learner uuid := md5('history-plan-1')::uuid;
  target history_units%rowtype;
  plan json;
  body text;
begin
  select * into strict target from history_units where n = 0;
  if (select count(*) from public.learning_events
      where user_id = learner and learning_context ->> 'unitId' = target.unit_id) <> 50 then
    raise exception 'Unexpected unit event count';
  end if;
  execute $query$
    explain (analyze, buffers, format json)
    select count(*) from public.learning_events where user_id = $1 and learning_context ->> 'unitId' = $2
  $query$ into plan using learner, target.unit_id;
  if not jsonb_path_exists(plan::jsonb, '$.**."Index Name" ? (@ == "learning_events_user_unit_idx")') then
    raise exception 'Unexpected unit event plan: %', plan;
  end if;

  -- SECURITY DEFINER 関数の呼び出しだけを EXPLAIN すると内部の走査が見えない。
  select prosrc into strict body from pg_proc
    where oid = 'public.fundamentals_current_candidate_final_sessions(uuid,text,text)'::regprocedure;
  body := replace(replace(replace(body, 'p_user_id', '$1'), 'p_unit_id', '$2'), 'p_content_version', '$3');
  execute 'explain (analyze, buffers, format json) ' || body into plan
    using learner, target.unit_id, target.content_version;
  if not jsonb_path_exists(plan::jsonb, '$.**."Index Name" ? (@ == "fundamentals_sessions_user_unit_version_idx")') then
    raise exception 'Unexpected session plan: %', plan;
  end if;
  if jsonb_path_exists(plan::jsonb, '$.**."Node Type" ? (@ == "Sort" || @ == "Incremental Sort")') then
    raise exception 'Unnecessary session ordering: %', plan;
  end if;
  if (select count(*) from jsonb_object_keys(public.fundamentals_current_candidate_final_sessions(
      learner, target.unit_id, target.content_version))) <> 5 then
    raise exception 'Unexpected version-specific session count';
  end if;
  if (select count(*) from jsonb_object_keys(public.fundamentals_current_candidate_final_sessions(
      learner, target.unit_id))) <> 10 then
    raise exception 'Unexpected submitted session count';
  end if;
end $$;

rollback;
