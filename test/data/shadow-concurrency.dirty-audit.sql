
do $test$
declare
  v_send_result integer;
  v_waiting boolean := false;
  v_result text;
  v_dirty boolean;
begin
  perform dblink_connect('formal-reset-aba-blocker', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-reset-aba-blocker');
  perform dblink_connect('formal-reset-aba-refresh', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-reset-aba-refresh');
  perform dblink_connect('formal-reset-aba-reset', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-reset-aba-reset');
  perform dblink_exec('formal-reset-aba-blocker', 'begin');
  perform dblink_exec('formal-reset-aba-blocker', $$insert into public.fundamentals_progress_shadow(user_id, unit_id, generation, revision, snapshot)
    values ('93939393-9393-4393-8393-939393939393', 'fundamentals.reset-aba', 0, 0, '{"status":"old"}'::jsonb)$$);
  perform dblink_exec('formal-reset-aba-blocker', $$insert into public.fundamentals_progress_shadow_dirty(user_id, unit_id, generation, reason, revision)
    values ('93939393-9393-4393-8393-939393939393', 'fundamentals.reset-aba', 0, 'refresh_failed', 0)$$);
  perform dblink_exec('formal-reset-aba-blocker',
    'lock table public.fundamentals_progress_shadow in access exclusive mode');
  perform dblink_exec('formal-reset-aba-refresh', 'begin');
  select dblink_send_query('formal-reset-aba-refresh', $$select public.refresh_fundamentals_progress_shadow(
    '93939393-9393-4393-8393-939393939393', 'fundamentals.reset-aba', 0)$$) into v_send_result;
  if v_send_result <> 1 then raise exception 'could not start reset ABA refresh'; end if;
  for i in 1..150 loop
    select exists (select 1 from pg_stat_activity
      where application_name = 'formal-reset-aba-refresh' and wait_event_type = 'Lock') into v_waiting;
    exit when v_waiting;
    perform pg_sleep(0.02);
  end loop;
  if not v_waiting then raise exception 'old refresh did not wait on shadow row'; end if;
  perform dblink_exec('formal-reset-aba-reset', 'begin');
  perform dblink_exec('formal-reset-aba-reset', 'set role authenticated');
  perform result from dblink('formal-reset-aba-reset', $$select set_config('request.jwt.claims',
    '{"sub":"93939393-9393-4393-8393-939393939393","role":"authenticated"}', false)$$) as row(result text);
  select dblink_send_query('formal-reset-aba-reset', 'select public.reset_my_learning_data(0)') into v_send_result;
  if v_send_result <> 1 then raise exception 'could not start reset ABA'; end if;
  for i in 1..200 loop
    exit when dblink_is_busy('formal-reset-aba-reset') = 0;
    perform pg_sleep(0.02);
  end loop;
  if dblink_is_busy('formal-reset-aba-reset') <> 0 then raise exception 'reset ABA remained blocked'; end if;
  perform result from dblink_get_result('formal-reset-aba-reset') as row(result text);
  perform result from dblink_get_result('formal-reset-aba-reset') as row(result text);
  perform dblink_exec('formal-reset-aba-reset', 'commit');
  perform dblink_exec('formal-reset-aba-blocker', $$insert into public.fundamentals_progress_shadow_dirty(user_id, unit_id, generation, reason, revision)
    values ('93939393-9393-4393-8393-939393939393', 'fundamentals.reset-aba', 1, 'refresh_failed', 0)
    on conflict (user_id, unit_id) do update set generation = excluded.generation,
      revision = public.fundamentals_progress_shadow_dirty.revision + 1$$);
  perform dblink_exec('formal-reset-aba-blocker', 'commit');
  for i in 1..150 loop
    exit when dblink_is_busy('formal-reset-aba-refresh') = 0;
    perform pg_sleep(0.02);
  end loop;
  select result into v_result from dblink_get_result('formal-reset-aba-refresh') as row(result text);
  perform result from dblink_get_result('formal-reset-aba-refresh') as row(result text);
  perform dblink_exec('formal-reset-aba-refresh', 'commit');
  select exists (select 1 from public.fundamentals_progress_shadow_dirty
    where user_id = '93939393-9393-4393-8393-939393939393'
      and unit_id = 'fundamentals.reset-aba' and generation = 1) into v_dirty;
  if not v_dirty then raise exception 'old refresh deleted the new-generation dirty marker'; end if;
  perform dblink_disconnect('formal-reset-aba-blocker');
  perform dblink_disconnect('formal-reset-aba-refresh');
  perform dblink_disconnect('formal-reset-aba-reset');
exception when others then
  begin perform dblink_exec('formal-reset-aba-blocker', 'rollback'); exception when others then null; end;
  begin perform dblink_exec('formal-reset-aba-refresh', 'rollback'); exception when others then null; end;
  begin perform dblink_exec('formal-reset-aba-reset', 'rollback'); exception when others then null; end;
  begin perform dblink_disconnect('formal-reset-aba-blocker'); exception when others then null; end;
  begin perform dblink_disconnect('formal-reset-aba-refresh'); exception when others then null; end;
  begin perform dblink_disconnect('formal-reset-aba-reset'); exception when others then null; end;
  raise;
end $test$;

begin;

do $test$
declare
  v_rpc jsonb;
  v_revision bigint;
  v_count text;
  v_dirty boolean;
begin
  perform dblink_connect('formal-rpc-lock-a', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-rpc-lock-a');
  perform dblink_connect('formal-rpc-lock-b', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-rpc-lock-b');
  perform dblink_exec('formal-rpc-lock-a', 'begin');
  perform dblink_exec('formal-rpc-lock-a', 'lock table public.fundamentals_progress_shadow in access exclusive mode');
  perform dblink_exec('formal-rpc-lock-b', 'begin');
  perform dblink_exec('formal-rpc-lock-b', 'set role authenticated');
  perform result from dblink('formal-rpc-lock-b', $$select set_config('request.jwt.claims',
    '{"sub":"92929292-9292-4292-8292-929292929292","role":"authenticated"}', false)$$) as row(result text);
  perform dblink_exec('formal-rpc-lock-b', 'set local lock_timeout = ''100ms''');
  select result into v_rpc from dblink('formal-rpc-lock-b', $$select public.record_fundamentals_step(
    'fundamentals.formal-concurrency', 'v1', 'slide', 'concurrency-slide-1', null,
    4, 0, '94949494-9494-4494-8494-949494949494', 5)$$) as row(result jsonb);
  if v_rpc is null then raise exception 'existing RPC returned no response under shadow lock'; end if;
  perform dblink_exec('formal-rpc-lock-b', 'commit');
  perform dblink_exec('formal-rpc-lock-a', 'commit');
  select revision into v_revision from public.fundamentals_unit_progress
   where user_id = '92929292-9292-4292-8292-929292929292'
     and unit_id = 'fundamentals.formal-concurrency' and content_version = 'v1';
  if v_revision <> 5 then raise exception 'existing RPC write was aborted by shadow lock: %', v_revision; end if;
  select exists (select 1 from public.fundamentals_progress_shadow_dirty
    where user_id = '92929292-9292-4292-8292-929292929292'
      and unit_id = 'fundamentals.formal-concurrency') into v_dirty;
  if not v_dirty then raise exception 'shadow lock failure was not recorded as dirty'; end if;
  perform dblink_exec('formal-rpc-lock-b', 'set role service_role');
  select result into v_count from dblink('formal-rpc-lock-b', 'select public.backfill_fundamentals_progress_shadow_all()') as row(result text);
  if v_count::bigint < 1 then raise exception 'dirty backfill did not process the source unit'; end if;
  perform dblink_disconnect('formal-rpc-lock-a');
  perform dblink_disconnect('formal-rpc-lock-b');
  if exists (select 1 from public.fundamentals_progress_shadow_dirty
    where user_id = '92929292-9292-4292-8292-929292929292'
      and unit_id = 'fundamentals.formal-concurrency') then
    raise exception 'successful backfill did not clear dirty marker';
  end if;
exception when others then
  begin perform dblink_exec('formal-rpc-lock-a', 'rollback'); exception when others then null; end;
  begin perform dblink_exec('formal-rpc-lock-b', 'rollback'); exception when others then null; end;
  begin perform dblink_disconnect('formal-rpc-lock-a'); exception when others then null; end;
  begin perform dblink_disconnect('formal-rpc-lock-b'); exception when others then null; end;
  raise;
end $test$;
