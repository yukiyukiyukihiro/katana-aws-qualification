-- Full non-production retirement rehearsal. All table reads use service-role audit RPCs.
begin;
set local lock_timeout = '250ms';
select set_config('request.jwt.claim.role', 'service_role', false);

-- Preserve a candidate-only checkpoint answer while the legacy source is
-- audited and retired; the post-retirement load must expose this value.
set local role postgres;
update public.fundamentals_progress_current_candidate
   set snapshot = jsonb_set(
     snapshot,
     '{answers}',
     '{"checkpoints":{"guard-question":["choice-a"]}}'::jsonb,
     true
   )
 where user_id = '78787878-7878-4787-8787-787878787878'
   and unit_id = 'fundamentals.cutover-guard';
reset role;

create temp table retirement_history_counts as
select value::bigint as generation,
       public.audit_fundamentals_progress_current_candidate_totals(value::bigint) as report
  from jsonb_array_elements_text(
    public.list_fundamentals_progress_current_candidate_generations()
  ) generations;

do $all_generations$
declare
  generation bigint;
  audit jsonb;
begin
  for generation in
    select h.generation from retirement_history_counts h order by h.generation
  loop
    perform public.backfill_fundamentals_progress_current_candidate(generation);
    select public.audit_fundamentals_progress_current_candidate(generation) into audit;
    if (audit->>'mismatchRows')::bigint <> 0 then
      raise exception 'candidate audit mismatch before retirement for generation %', generation;
    end if;
  end loop;
end $all_generations$;

-- Two-connection rehearsal: a legacy writer holds its row lock while the
-- retirement transaction waits for the table lock.  The writer must finish,
-- then retirement must complete without a deadlock and roll back cleanly.
commit;
begin;
do $retirement_race$
declare
  v_waiting boolean := false;
  v_result text;
  v_discard bigint;
begin
  perform dblink_connect(
    'retirement_writer',
    'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=retirement-writer'
  );
  perform dblink_connect(
    'retirement_rpc',
    'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=retirement-rpc options=''-c statement_timeout=3000'''
  );
  perform dblink_exec('retirement_writer', 'set role postgres');
  perform dblink_exec(
    'retirement_writer',
    $outer$do $inner$begin perform set_config('request.jwt.claims','{"sub":"78787878-7878-4787-8787-787878787878","role":"authenticated"}',false); end$inner$;$outer$
  );
  perform dblink_exec('retirement_writer', 'begin');
  perform dblink_exec(
    'retirement_writer',
    $outer$do $inner$begin perform 1 from public.fundamentals_unit_progress
      where user_id = '78787878-7878-4787-8787-787878787878'
        and unit_id = 'fundamentals.cutover-guard' for update; end$inner$;$outer$
  );
  perform dblink_exec('retirement_rpc', 'set role service_role');
  perform dblink_exec('retirement_rpc', $outer$do $inner$begin perform set_config('request.jwt.claim.role','service_role',false); end$inner$;$outer$);
  perform dblink_exec('retirement_rpc', 'begin');
  perform dblink_send_query(
    'retirement_rpc',
    $$select public.retire_fundamentals_progress_current_candidate(0)$$
  );
  for attempt in 1..50 loop
    select exists (
      select 1 from pg_stat_activity
       where application_name = 'retirement-rpc'
         and wait_event_type = 'Lock'
    ) into v_waiting;
    exit when v_waiting;
    perform pg_sleep(0.01);
  end loop;
  if not v_waiting then
    raise exception 'retirement connection did not wait for the writer lock';
  end if;
  perform dblink_exec('retirement_writer', 'commit');
  select string_agg(result, E'\n') into v_result from dblink_get_result('retirement_rpc') as result(result text);
  select count(*) into v_discard from dblink_get_result('retirement_rpc') as result(result text);
  if v_result is null then
    raise exception 'retirement returned no result after writer commit';
  end if;
  perform dblink_exec('retirement_rpc', 'rollback');
  perform dblink_disconnect('retirement_writer');
  perform dblink_disconnect('retirement_rpc');
exception when others then
  begin perform dblink_exec('retirement_writer', 'rollback'); exception when others then null; end;
  begin perform dblink_exec('retirement_rpc', 'rollback'); exception when others then null; end;
  begin perform dblink_disconnect('retirement_writer'); exception when others then null; end;
  begin perform dblink_disconnect('retirement_rpc'); exception when others then null; end;
  raise;
end $retirement_race$;
