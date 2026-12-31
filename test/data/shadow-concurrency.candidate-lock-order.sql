
do $test$
declare
  v_waiting boolean := false;
  v_lock boolean;
  v_snapshot jsonb;
  v_result text;
begin
  perform dblink_connect('formal-backfill-a', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-backfill-a');
  perform dblink_connect('formal-backfill-b', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-backfill-b');
  perform dblink_connect('formal-backfill-observer', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-backfill-observer');
  perform dblink_exec('formal-backfill-a', 'begin');
  select result into v_lock from dblink('formal-backfill-a', $$select pg_try_advisory_xact_lock(hashtextextended(
    '92929292-9292-4292-8292-929292929292:fundamentals.formal-concurrency', 207005))$$) as row(result boolean);
  if not v_lock then raise exception 'backfill lock fixture was not acquired'; end if;
  perform dblink_exec('formal-backfill-a', $$update public.fundamentals_unit_progress
    set completed_slide_ids = '["concurrency-slide-1", "refresh"]'::jsonb, revision = 4
    where user_id = '92929292-9292-4292-8292-929292929292'
      and unit_id = 'fundamentals.formal-concurrency' and content_version = 'v1'$$);
  perform dblink_exec('formal-backfill-b', 'begin');
  perform dblink_send_query('formal-backfill-b', $$select pg_advisory_xact_lock(hashtextextended(
    '92929292-9292-4292-8292-929292929292:fundamentals.formal-concurrency', 207005))$$);
  for i in 1..100 loop
    select result into v_waiting from dblink('formal-backfill-observer', $$select exists (
      select 1 from pg_locks l join pg_stat_activity a on a.pid = l.pid
       where a.application_name = 'formal-backfill-b' and l.locktype = 'advisory' and not l.granted)$$) as row(result boolean);
    exit when v_waiting;
    perform pg_sleep(0.02);
  end loop;
  if not v_waiting then raise exception 'backfill did not wait for source refresh lock'; end if;
  perform dblink_exec('formal-backfill-a', 'commit');
  for i in 1..100 loop
    exit when dblink_is_busy('formal-backfill-b') = 0;
    perform pg_sleep(0.02);
  end loop;
  perform result from dblink_get_result('formal-backfill-b') as row(result text);
  perform result from dblink_get_result('formal-backfill-b') as row(result text);
  perform dblink_exec('formal-backfill-b', 'set role service_role');
  select result into v_result from dblink('formal-backfill-b', 'select public.backfill_fundamentals_progress_shadow_all()') as row(result text);
  if v_result::bigint < 1 then raise exception 'backfill did not process a source unit: %', v_result; end if;
  perform dblink_exec('formal-backfill-b', 'commit');
  select snapshot into v_snapshot from public.fundamentals_progress_shadow
   where user_id = '92929292-9292-4292-8292-929292929292'
     and unit_id = 'fundamentals.formal-concurrency';
  if (v_snapshot->'provenance'->'watermarks'->'progress' @> '[{"contentVersion":"v1","revision":4}]'::jsonb) is not true
     or (v_snapshot->'provenance'->'watermarks'->'progress' @> '[{"contentVersion":"v2","revision":2}]'::jsonb) is not true then
    raise exception 'backfill regressed a concurrent source watermark: %', v_snapshot;
  end if;
  perform dblink_disconnect('formal-backfill-a');
  perform dblink_disconnect('formal-backfill-b');
  perform dblink_disconnect('formal-backfill-observer');
exception when others then
  begin perform dblink_exec('formal-backfill-a', 'rollback'); exception when others then null; end;
  begin perform dblink_exec('formal-backfill-b', 'rollback'); exception when others then null; end;
  begin perform dblink_disconnect('formal-backfill-a'); exception when others then null; end;
  begin perform dblink_disconnect('formal-backfill-b'); exception when others then null; end;
  begin perform dblink_disconnect('formal-backfill-observer'); exception when others then null; end;
  raise;
end $test$;
