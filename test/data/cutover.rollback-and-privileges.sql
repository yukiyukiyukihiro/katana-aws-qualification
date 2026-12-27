do $wait$
declare v_waiting boolean := false;
begin
  for i in 1..50 loop
    perform pg_stat_clear_snapshot();
    select exists (
      select 1 from pg_stat_activity
       where application_name = 'cutover_guard_dml'
         and query like '%fundamentals_unit_progress%'
         and wait_event_type = 'Lock'
    ) into v_waiting;
    exit when v_waiting;
    perform pg_sleep(0.01);
  end loop;
  if not v_waiting then raise exception 'legacy DML did not wait for cutover lock'; end if;
end $wait$;
commit;
select dblink_get_result('cutover_guard_dml');
select dblink_disconnect('cutover_guard_dml');
set role service_role;
select set_config('request.jwt.claim.role', 'service_role', false);
do $test$
declare v_result jsonb;
begin
  select public.audit_fundamentals_progress_current_candidate(0) into v_result;
  if (v_result->>'mismatchRows')::integer = 0 then
    raise exception 'audit missed committed legacy DML: %', v_result;
  end if;
  perform public.backfill_fundamentals_progress_current_candidate(0);
  select public.audit_fundamentals_progress_current_candidate(0) into v_result;
  if v_result->>'phase' <> 'verified' then raise exception 'DML repair audit failed: %', v_result; end if;
end $test$;
reset role;

-- A failed/rolled-back rehearsal must not remove either source or candidate.
reset role;
begin;
  drop table public.fundamentals_unit_progress;
do $rehearsal$
begin
  if to_regclass('public.fundamentals_unit_progress') is not null then
    raise exception 'source table was not dropped inside rehearsal';
  end if;
  if not exists (select 1 from public.fundamentals_progress_current_candidate where unit_id = 'fundamentals.cutover-guard') then
    raise exception 'candidate row disappeared during rehearsal';
  end if;
end $rehearsal$;
rollback;
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"78787878-7878-4787-8787-787878787878","role":"authenticated"}', false);
do $test$
begin
  if to_regclass('public.fundamentals_unit_progress') is null then
    raise exception 'rollback did not restore legacy source';
  end if;
  if jsonb_array_length(public.load_fundamentals_progress_current_candidate(0)) <> 1 then
    raise exception 'rollback lost candidate row';
  end if;
end $test$;
reset role;

do $test$
begin
  if has_function_privilege('anon', 'public.backfill_fundamentals_progress_current_candidate(bigint)', 'execute')
     or has_function_privilege('authenticated', 'public.audit_fundamentals_progress_current_candidate(bigint)', 'execute') then
    raise exception 'cutover guard leaked to client roles';
  end if;
  if has_function_privilege('anon', 'public.fundamentals_current_candidate_shadow_source(uuid,text)', 'execute')
     or has_function_privilege('authenticated', 'public.fundamentals_current_candidate_shadow_source(uuid,text)', 'execute')
     or has_function_privilege('anon', 'public.fundamentals_current_candidate_shadow_snapshot(uuid,text,bigint)', 'execute')
     or has_function_privilege('authenticated', 'public.fundamentals_current_candidate_shadow_snapshot(uuid,text,bigint)', 'execute') then
    raise exception 'migration shadow helper leaked to an API role';
  end if;
end $test$;
reset role;
select 'cutover guard: backfill, audit mismatch, rollback and transactional retirement rehearsal verified' as verification;
