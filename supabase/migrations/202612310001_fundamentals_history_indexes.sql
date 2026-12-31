begin;

-- スナップショット作成時は単元ごとに履歴件数を数える。単元のない通常演習は索引に載せない。
create index learning_events_user_unit_idx
  on public.learning_events (user_id, (learning_context ->> 'unitId'))
  where learning_context ->> 'unitId' is not null;

-- 下書き限定の一意索引では提出済みを含む再開履歴を取得できない。全版の照会にも先頭2列を使う。
create index fundamentals_sessions_user_unit_version_idx
  on public.fundamentals_final_sessions (user_id, unit_id, content_version);

-- 主キー (user_id, session_id) により同一利用者の JSONB キーは一意。
-- 同じキーへの上書きが起こらないため、集約前に全セッションを並べ替える必要はない。
create or replace function public.fundamentals_current_candidate_final_sessions(
  p_user_id uuid, p_unit_id text, p_content_version text default null
) returns jsonb language sql stable security definer
set search_path = public, auth, extensions as $$
  select coalesce(jsonb_object_agg(session_id::text, jsonb_build_object(
    'sessionId', session_id::text,
    'contentVersion', content_version,
    'catalogHash', encode(catalog_hash, 'hex'),
    'startHash', encode(start_hash, 'hex'),
    'questionOrder', question_order,
    'state', state,
    'position', position,
    'responses', responses,
    'score', score,
    'requiredScore', required_score,
    'passed', passed,
    'startedAt', started_at,
    'submittedAt', submitted_at,
    'submittedReceivedAt', submitted_received_at,
    'submissionHash', case when submission_hash is null then null else encode(submission_hash, 'hex') end,
    'revision', revision
  )), '{}'::jsonb)
  from public.fundamentals_final_sessions
  where user_id = p_user_id and unit_id = p_unit_id
    and (p_content_version is null or content_version = p_content_version)
$$;

analyze public.learning_events;
analyze public.fundamentals_final_sessions;

commit;
