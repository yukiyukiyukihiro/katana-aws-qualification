-- The formal shadow uses one advisory key per user/unit. Verify that a
-- waiting source trigger and a waiting backfill do not lose source watermarks.
create extension if not exists dblink;
commit;
insert into auth.users (id, email) values
  ('92929292-9292-4292-8292-929292929292', 'fundamentals-formal-concurrency@example.test'),
  ('93939393-9393-4393-8393-939393939393', 'fundamentals-formal-reset-aba@example.test');
insert into public.learning_state(user_id) values
  ('92929292-9292-4292-8292-929292929292'),
  ('93939393-9393-4393-8393-939393939393');
insert into public.published_fundamentals_catalogs(unit_id, content_version, content_hash, plan, final_questions)
values
  ('fundamentals.formal-concurrency', 'v1', extensions.digest('formal-concurrency-v1', 'sha256'),
    '[{"position":0,"kind":"slide","id":"concurrency-slide-1","required":true}]'::jsonb,
    (select jsonb_agg(jsonb_build_object('position', item - 1, 'questionId', 'concurrency-q' || item,
      'revision', 1, 'sourceVersion', 'v1', 'category', 'formal', 'selectionPolarity', 'correct',
      'requiredChoices', 1, 'choiceIds', '["a","b"]'::jsonb, 'correctChoiceIds', '["a"]'::jsonb)
      order by item) from generate_series(1, 12) questions(item))),
  ('fundamentals.formal-concurrency', 'v2', extensions.digest('formal-concurrency-v2', 'sha256'),
    '[{"position":0,"kind":"slide","id":"concurrency-slide-2","required":true}]'::jsonb,
    (select jsonb_agg(jsonb_build_object('position', item - 1, 'questionId', 'concurrency-q' || item,
      'revision', 1, 'sourceVersion', 'v2', 'category', 'formal', 'selectionPolarity', 'correct',
      'requiredChoices', 1, 'choiceIds', '["a","b"]'::jsonb, 'correctChoiceIds', '["a"]'::jsonb)
      order by item) from generate_series(1, 12) questions(item)));
insert into public.fundamentals_unit_progress(user_id, unit_id, content_version, completed_slide_ids, revision)
values
  ('92929292-9292-4292-8292-929292929292', 'fundamentals.formal-concurrency', 'v1', '["concurrency-slide-1"]', 1),
  ('92929292-9292-4292-8292-929292929292', 'fundamentals.formal-concurrency', 'v2', '["concurrency-slide-2"]', 1);
commit;

do $test$
declare
  v_waiting boolean := false;
  v_lock boolean;
  v_snapshot jsonb;
  v_result text;
begin
  perform dblink_connect('formal-concurrent-a', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-concurrent-a');
  perform dblink_connect('formal-concurrent-b', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-concurrent-b');
  perform dblink_connect('formal-concurrent-observer', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-concurrent-observer');
  perform dblink_exec('formal-concurrent-a', 'begin');
  select result into v_lock from dblink('formal-concurrent-a', $$select pg_try_advisory_xact_lock(hashtextextended(
    '92929292-9292-4292-8292-929292929292:fundamentals.formal-concurrency', 207005))$$) as row(result boolean);
  if not v_lock then raise exception 'source lock fixture was not acquired'; end if;
  perform dblink_exec('formal-concurrent-a', $$update public.fundamentals_unit_progress
    set completed_slide_ids = '["concurrency-slide-1", "a"]'::jsonb, revision = 3
    where user_id = '92929292-9292-4292-8292-929292929292'
      and unit_id = 'fundamentals.formal-concurrency' and content_version = 'v1'$$);
  perform dblink_exec('formal-concurrent-b', 'begin');
  perform dblink_send_query('formal-concurrent-b', $$select pg_advisory_xact_lock(hashtextextended(
    '92929292-9292-4292-8292-929292929292:fundamentals.formal-concurrency', 207005))$$);
  for i in 1..100 loop
    select result into v_waiting from dblink('formal-concurrent-observer', $$select exists (
      select 1 from pg_locks l join pg_stat_activity a on a.pid = l.pid
       where a.application_name = 'formal-concurrent-b' and l.locktype = 'advisory' and not l.granted)$$) as row(result boolean);
    exit when v_waiting;
    perform pg_sleep(0.02);
  end loop;
  if not v_waiting then raise exception 'second source update did not wait for unit shadow lock'; end if;
  perform dblink_exec('formal-concurrent-a', 'commit');
  for i in 1..100 loop
    exit when dblink_is_busy('formal-concurrent-b') = 0;
    perform pg_sleep(0.02);
  end loop;
  perform result from dblink_get_result('formal-concurrent-b') as row(result text);
  perform result from dblink_get_result('formal-concurrent-b') as row(result text);
  perform dblink_exec('formal-concurrent-b', $$update public.fundamentals_unit_progress
    set completed_slide_ids = '["concurrency-slide-2", "b"]'::jsonb, revision = 2
    where user_id = '92929292-9292-4292-8292-929292929292'
      and unit_id = 'fundamentals.formal-concurrency' and content_version = 'v2'$$);
  perform dblink_exec('formal-concurrent-b', 'commit');
  select snapshot into v_snapshot from public.fundamentals_progress_shadow
   where user_id = '92929292-9292-4292-8292-929292929292'
     and unit_id = 'fundamentals.formal-concurrency';
  if v_snapshot->>'status' <> 'needs_review'
     or (v_snapshot->'provenance'->'watermarks'->'progress' @> '[{"contentVersion":"v1","revision":3}]'::jsonb) is not true
     or (v_snapshot->'provenance'->'watermarks'->'progress' @> '[{"contentVersion":"v2","revision":2}]'::jsonb) is not true then
    raise exception 'concurrent source update lost a watermark: %', v_snapshot;
  end if;
  perform dblink_disconnect('formal-concurrent-a');
  perform dblink_disconnect('formal-concurrent-b');
  perform dblink_disconnect('formal-concurrent-observer');
exception when others then
  begin perform dblink_exec('formal-concurrent-a', 'rollback'); exception when others then null; end;
  begin perform dblink_exec('formal-concurrent-b', 'rollback'); exception when others then null; end;
  begin perform dblink_disconnect('formal-concurrent-a'); exception when others then null; end;
  begin perform dblink_disconnect('formal-concurrent-b'); exception when others then null; end;
  begin perform dblink_disconnect('formal-concurrent-observer'); exception when others then null; end;
  raise;
end $test$;
