
do $test$
declare
  v_claim text := jsonb_build_object(
    'sub', '7e777777-7777-4777-8777-777777777777', 'role', 'authenticated'
  )::text;
  v_waited boolean := false;
  v_status text;
  v_index integer;
  v_step text := 'connect';
begin
  perform dblink_connect('fundamentals_resume_lock', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only');
  perform dblink_connect('fundamentals_resume_resolve', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only options=''-c statement_timeout=2000''');
  v_step := 'configure';
  perform dblink_exec('fundamentals_resume_lock', 'set role authenticated');
  perform dblink_exec('fundamentals_resume_resolve', 'set role authenticated');
  perform dblink_exec('fundamentals_resume_lock', format('set request.jwt.claims=%L', v_claim));
  perform dblink_exec('fundamentals_resume_resolve', format('set request.jwt.claims=%L', v_claim));
  v_step := 'hold lock';
  perform dblink_exec('fundamentals_resume_lock', 'begin');
  perform dblink_send_query(
    'fundamentals_resume_lock',
    $$select public.resolve_fundamentals_final_draft('fundamentals.resume-race', 0);
      select pg_sleep(1)$$
  );
  v_step := 'send waiter';
  perform dblink_send_query(
    'fundamentals_resume_resolve',
    $$select public.resolve_fundamentals_final_draft('fundamentals.resume-race', 0)$$
  );
  v_step := 'observe waiter';
  for v_index in 1..20 loop
    if dblink_is_busy('fundamentals_resume_resolve') = 1 then
      v_waited := true;
      exit;
    end if;
    perform pg_sleep(0.05);
  end loop;
  if not v_waited then
    raise exception 'resolver did not wait for the held session lock';
  end if;
  v_step := 'finish holder';
  while dblink_is_busy('fundamentals_resume_lock') = 1 loop
    perform pg_sleep(0.05);
  end loop;
  perform * from dblink_get_result('fundamentals_resume_lock') as result(value text);
  perform * from dblink_get_result('fundamentals_resume_lock') as result(value text);
  perform * from dblink_get_result('fundamentals_resume_lock') as result(value text);
  v_step := 'release holder';
  perform dblink_exec('fundamentals_resume_lock', 'commit');
  v_step := 'consume waiter';
  select result into v_status
    from dblink_get_result('fundamentals_resume_resolve') as result(value text);
  if v_status is null or v_status not like '%ready%' then
    raise exception 'resolver did not complete after lock release: %', v_status;
  end if;
  v_step := 'disconnect';
  perform dblink_disconnect('fundamentals_resume_lock');
  perform dblink_disconnect('fundamentals_resume_resolve');
exception when others then
  perform dblink_disconnect('fundamentals_resume_lock');
  perform dblink_disconnect('fundamentals_resume_resolve');
  raise exception 'deterministic concurrent draft resolve failed at %: %', v_step, sqlerrm;
end $test$;

begin;
set local role authenticated;
select set_config(
  'request.jwt.claims',
  jsonb_build_object('sub', '7e777777-7777-4777-8777-777777777777', 'role', 'authenticated')::text,
  true
);
select public.reset_my_learning_data(0);
commit;
