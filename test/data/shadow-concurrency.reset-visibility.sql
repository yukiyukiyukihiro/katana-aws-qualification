
do $test$
declare
  v_send_result integer;
  v_result text;
begin
  perform dblink_connect('formal-dirty-lock-a', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-dirty-lock-a');
  perform dblink_connect('formal-dirty-lock-b', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-dirty-lock-b');
  perform dblink_exec('formal-dirty-lock-a', 'begin');
  perform dblink_exec('formal-dirty-lock-a', $$insert into public.fundamentals_progress_shadow_dirty(user_id, unit_id, generation, reason)
    values ('92929292-9292-4292-8292-929292929292', 'fundamentals.formal-concurrency', 0, 'refresh_failed')$$);
  perform dblink_exec('formal-dirty-lock-a', 'lock table public.fundamentals_progress_shadow in access exclusive mode');
  perform dblink_exec('formal-dirty-lock-b', 'begin');
  perform dblink_exec('formal-dirty-lock-b', 'set local lock_timeout = ''100ms''');
  perform result from dblink('formal-dirty-lock-b', $$select set_config('request.jwt.claims',
    '{"sub":"92929292-9292-4292-8292-929292929292","role":"authenticated"}', false)$$) as row(result text);
  select dblink_send_query('formal-dirty-lock-b', $$update public.fundamentals_unit_progress
    set revision = revision + 1
    where user_id = '92929292-9292-4292-8292-929292929292'
      and unit_id = 'fundamentals.formal-concurrency' and content_version = 'v1'$$) into v_send_result;
  if v_send_result <> 1 then raise exception 'could not start dirty-lock source update'; end if;
  for i in 1..150 loop
    exit when dblink_is_busy('formal-dirty-lock-b') = 0;
    perform pg_sleep(0.02);
  end loop;
  if dblink_is_busy('formal-dirty-lock-b') <> 0 then
    raise exception 'legacy save remained blocked by dirty marker lock';
  end if;
  select result into v_result from dblink_get_result('formal-dirty-lock-b') as row(result text);
  perform result from dblink_get_result('formal-dirty-lock-b') as row(result text);
  perform dblink_exec('formal-dirty-lock-b', 'commit');
  perform dblink_exec('formal-dirty-lock-a', 'rollback');
  perform dblink_disconnect('formal-dirty-lock-a');
  perform dblink_disconnect('formal-dirty-lock-b');
  if v_result is null then raise exception 'dirty-lock source update returned no result'; end if;
exception when others then
  begin perform dblink_exec('formal-dirty-lock-a', 'rollback'); exception when others then null; end;
  begin perform dblink_exec('formal-dirty-lock-b', 'rollback'); exception when others then null; end;
  begin perform dblink_disconnect('formal-dirty-lock-a'); exception when others then null; end;
  begin perform dblink_disconnect('formal-dirty-lock-b'); exception when others then null; end;
  raise;
end $test$;

do $test$
declare
  v_send_result integer;
  v_result text;
begin
  perform dblink_connect('formal-reset-lock-a', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-reset-lock-a');
  perform dblink_connect('formal-reset-lock-b', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-reset-lock-b');
  perform dblink_exec('formal-reset-lock-a', 'begin');
  perform dblink_exec('formal-reset-lock-a', $$insert into public.fundamentals_progress_shadow_dirty(user_id, unit_id, generation, reason)
    values ('92929292-9292-4292-8292-929292929292', 'fundamentals.formal-concurrency', 0, 'refresh_failed')
    on conflict (user_id, unit_id) do nothing$$);
  perform result from dblink('formal-reset-lock-a', $$select 1 from public.fundamentals_progress_shadow
    where user_id = '92929292-9292-4292-8292-929292929292'
      and unit_id = 'fundamentals.formal-concurrency' for update$$) as row(result text);
  perform result from dblink('formal-reset-lock-a', $$select 1 from public.fundamentals_progress_shadow_dirty
    where user_id = '92929292-9292-4292-8292-929292929292'
      and unit_id = 'fundamentals.formal-concurrency' for update$$) as row(result text);
  perform dblink_exec('formal-reset-lock-b', 'begin');
  perform dblink_exec('formal-reset-lock-b', 'set role authenticated');
  perform result from dblink('formal-reset-lock-b', $$select set_config('request.jwt.claims',
    '{"sub":"92929292-9292-4292-8292-929292929292","role":"authenticated"}', false)$$) as row(result text);
  select dblink_send_query('formal-reset-lock-b', 'select public.reset_my_learning_data(0)') into v_send_result;
  if v_send_result <> 1 then raise exception 'could not start reset under shadow lock'; end if;
  for i in 1..200 loop
    exit when dblink_is_busy('formal-reset-lock-b') = 0;
    perform pg_sleep(0.02);
  end loop;
  if dblink_is_busy('formal-reset-lock-b') <> 0 then
    raise exception 'legacy reset remained blocked by shadow/dirty row locks';
  end if;
  select result into v_result from dblink_get_result('formal-reset-lock-b') as row(result text);
  perform result from dblink_get_result('formal-reset-lock-b') as row(result text);
  perform dblink_exec('formal-reset-lock-b', 'commit');
  perform dblink_exec('formal-reset-lock-a', 'rollback');
  perform dblink_exec('formal-reset-lock-b', 'set role authenticated');
  select result into v_result from dblink('formal-reset-lock-b', 'select public.load_fundamentals_progress_shadow(1)') as row(result text);
  if v_result <> '[]' then raise exception 'old shadow rows reappeared after reset: %', v_result; end if;
  perform dblink_disconnect('formal-reset-lock-a');
  perform dblink_disconnect('formal-reset-lock-b');
exception when others then
  begin perform dblink_exec('formal-reset-lock-a', 'rollback'); exception when others then null; end;
  begin perform dblink_exec('formal-reset-lock-b', 'rollback'); exception when others then null; end;
  begin perform dblink_disconnect('formal-reset-lock-a'); exception when others then null; end;
  begin perform dblink_disconnect('formal-reset-lock-b'); exception when others then null; end;
  raise;
end $test$;

commit;

do $test$
begin
  update public.fundamentals_progress_shadow
     set generation = 0, revision = 9,
         snapshot = '{"reached": ["stale"], "answers": {}, "status": "saved"}'::jsonb
   where user_id = '92929292-9292-4292-8292-929292929292'
     and unit_id = 'fundamentals.formal-concurrency';
  if not found then raise exception 'shadow fixture row was not created'; end if;
  insert into public.fundamentals_progress_shadow_dirty(user_id, unit_id, generation, reason)
  values (
    '92929292-9292-4292-8292-929292929292',
    'fundamentals.formal-concurrency',
    1,
    'refresh_failed'
  ) on conflict (user_id, unit_id) do update
    set generation = excluded.generation, reason = excluded.reason;
end $test$;

do $test$
declare
  v_result text;
begin
  perform dblink_connect('formal-reset-stale-shadow', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-reset-stale-shadow');
  perform result from dblink('formal-reset-stale-shadow', $$select set_config('request.jwt.claims',
    '{"sub":"92929292-9292-4292-8292-929292929292","role":"authenticated"}', false)$$) as row(result text);
  perform dblink_exec('formal-reset-stale-shadow', 'set role authenticated');
  select result into v_result from dblink('formal-reset-stale-shadow',
    'select public.load_fundamentals_progress_shadow(1)') as row(result text);
  if v_result::jsonb @> '[{"unitId":"fundamentals.formal-concurrency","generation":1,"snapshot":{"status":"dirty"}}]'::jsonb is not true then
    raise exception 'new-generation dirty row was hidden by stale shadow: %', v_result;
  end if;
  perform dblink_disconnect('formal-reset-stale-shadow');
exception when others then
  begin perform dblink_disconnect('formal-reset-stale-shadow'); exception when others then null; end;
  raise;
end $test$;

delete from auth.users where id in (
  '92929292-9292-4292-8292-929292929292',
  '93939393-9393-4393-8393-939393939393'
);
select 'formal shadow concurrency: source revisions, backfill wait, backfill/source dirty ordering, reset ABA protection, dirty marker lock timeout, reset lock timeout, stale shadow/new dirty visibility, and existing RPC under shadow lock preserved data without deadlock.' as verification;
