
do $test$
declare
  v_send_result integer;
  v_waiting boolean := false;
  v_result text;
  v_snapshot jsonb;
  v_dirty boolean;
  v_dirty_before bigint;
  v_dirty_after bigint;
begin
  perform dblink_connect('formal-backfill-race-blocker', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-backfill-race-blocker');
  perform dblink_connect('formal-backfill-race-backfill', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-backfill-race-backfill');
  perform dblink_connect('formal-backfill-race-source', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-backfill-race-source');
  perform dblink_exec('formal-backfill-race-blocker', 'begin');
  perform dblink_exec('formal-backfill-race-blocker', $$insert into public.fundamentals_progress_shadow_dirty(user_id, unit_id, generation, reason, revision, updated_at)
    values ('92929292-9292-4292-8292-929292929292', 'fundamentals.formal-concurrency', 0, 'refresh_failed', 0, timestamp '2000-01-01 00:00:00+00')
    on conflict (user_id, unit_id) do update set generation = excluded.generation,
      revision = public.fundamentals_progress_shadow_dirty.revision + 1,
      updated_at = timestamp '2000-01-01 00:00:00+00'$$);
  perform dblink_exec('formal-backfill-race-blocker', 'commit');
  perform dblink_exec('formal-backfill-race-blocker', 'begin');
  select revision into v_dirty_before from public.fundamentals_progress_shadow_dirty
   where user_id = '92929292-9292-4292-8292-929292929292'
     and unit_id = 'fundamentals.formal-concurrency';
  perform result from dblink('formal-backfill-race-blocker', $$select 1 from public.fundamentals_progress_shadow
    where user_id = '92929292-9292-4292-8292-929292929292'
      and unit_id = 'fundamentals.formal-concurrency' for update$$) as row(result text);
  perform dblink_exec('formal-backfill-race-backfill', 'begin');
  perform dblink_exec('formal-backfill-race-backfill', 'set role service_role');
  select dblink_send_query('formal-backfill-race-backfill', $$select public.backfill_fundamentals_progress_shadow(
    '92929292-9292-4292-8292-929292929292', 'fundamentals.formal-concurrency', 0)$$) into v_send_result;
  if v_send_result <> 1 then raise exception 'could not start backfill race'; end if;
  for i in 1..150 loop
    select exists (select 1 from pg_stat_activity
      where application_name = 'formal-backfill-race-backfill' and wait_event_type = 'Lock')
      into v_waiting;
    exit when v_waiting;
    perform pg_sleep(0.02);
  end loop;
  if not v_waiting then raise exception 'backfill did not reach the shadow write lock'; end if;
  perform dblink_exec('formal-backfill-race-source', 'begin');
  perform dblink_exec('formal-backfill-race-source', 'set local lock_timeout = ''100ms''');
  perform result from dblink('formal-backfill-race-source', $$select set_config('request.jwt.claims',
    '{"sub":"92929292-9292-4292-8292-929292929292","role":"authenticated"}', false)$$) as row(result text);
  select dblink_send_query('formal-backfill-race-source', $$update public.fundamentals_unit_progress
    set completed_slide_ids = '["concurrency-slide-1", "race"]'::jsonb, revision = 4
    where user_id = '92929292-9292-4292-8292-929292929292'
      and unit_id = 'fundamentals.formal-concurrency' and content_version = 'v1'$$) into v_send_result;
  if v_send_result <> 1 then raise exception 'could not start source write during backfill race'; end if;
  for i in 1..150 loop
    exit when dblink_is_busy('formal-backfill-race-source') = 0;
    perform pg_sleep(0.02);
  end loop;
  if dblink_is_busy('formal-backfill-race-source') <> 0 then
    raise exception 'source write remained blocked during backfill race';
  end if;
  perform result from dblink_get_result('formal-backfill-race-source') as row(result text);
  perform result from dblink_get_result('formal-backfill-race-source') as row(result text);
  perform dblink_exec('formal-backfill-race-source', 'commit');
  perform dblink_exec('formal-backfill-race-source', 'set role supabase_auth_admin');
  perform dblink_exec('formal-backfill-race-source', 'begin');
  perform dblink_exec('formal-backfill-race-source', $$update public.fundamentals_progress_shadow_dirty
    set revision = revision + 1, updated_at = timestamp '2000-01-01 00:00:00+00'
    where user_id = '92929292-9292-4292-8292-929292929292'
      and unit_id = 'fundamentals.formal-concurrency'$$);
  perform dblink_exec('formal-backfill-race-source', 'commit');
  select revision into v_dirty_after from public.fundamentals_progress_shadow_dirty
   where user_id = '92929292-9292-4292-8292-929292929292'
     and unit_id = 'fundamentals.formal-concurrency';
  if v_dirty_after is null or v_dirty_after = v_dirty_before then
    raise exception 'source write did not advance dirty marker revision: before %, after %', v_dirty_before, v_dirty_after;
  end if;
  select exists (select 1 from public.fundamentals_progress_shadow_dirty
    where user_id = '92929292-9292-4292-8292-929292929292'
      and unit_id = 'fundamentals.formal-concurrency') into v_dirty;
  if not v_dirty then raise exception 'source write did not leave a dirty marker'; end if;
  perform dblink_exec('formal-backfill-race-blocker', 'commit');
  for i in 1..150 loop
    exit when dblink_is_busy('formal-backfill-race-backfill') = 0;
    perform pg_sleep(0.02);
  end loop;
  select result into v_result from dblink_get_result('formal-backfill-race-backfill') as row(result text);
  perform result from dblink_get_result('formal-backfill-race-backfill') as row(result text);
  perform dblink_exec('formal-backfill-race-backfill', 'commit');
  select snapshot into v_snapshot from public.fundamentals_progress_shadow
   where user_id = '92929292-9292-4292-8292-929292929292'
     and unit_id = 'fundamentals.formal-concurrency';
  if (v_snapshot->'provenance'->'watermarks'->'progress' @> '[{"contentVersion":"v1","revision":4}]'::jsonb) is not true then
    raise exception 'backfill saved an old snapshot after the source dirty commit: %', v_snapshot;
  end if;
  perform dblink_disconnect('formal-backfill-race-blocker');
  perform dblink_disconnect('formal-backfill-race-backfill');
  perform dblink_disconnect('formal-backfill-race-source');
exception when others then
  begin perform dblink_exec('formal-backfill-race-blocker', 'rollback'); exception when others then null; end;
  begin perform dblink_exec('formal-backfill-race-backfill', 'rollback'); exception when others then null; end;
  begin perform dblink_exec('formal-backfill-race-source', 'rollback'); exception when others then null; end;
  begin perform dblink_disconnect('formal-backfill-race-blocker'); exception when others then null; end;
  begin perform dblink_disconnect('formal-backfill-race-backfill'); exception when others then null; end;
  begin perform dblink_disconnect('formal-backfill-race-source'); exception when others then null; end;
  raise;
end $test$;
