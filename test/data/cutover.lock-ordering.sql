rollback;
reset role;
set local role postgres;
update public.fundamentals_unit_progress
   set completed_slide_ids = '["guard-slide", "guard-slide-2"]', revision = revision + 1
 where user_id = '78787878-7878-4787-8787-787878787878'
   and unit_id = 'fundamentals.cutover-guard';
delete from public.fundamentals_progress_current_candidate
 where user_id = '78787878-7878-4787-8787-787878787878'
   and unit_id = 'fundamentals.cutover-guard';
reset role;
set role service_role;
select set_config('request.jwt.claim.role', 'service_role', false);
do $test$
declare v_result jsonb;
begin
  select public.audit_fundamentals_progress_current_candidate(0) into v_result;
  if v_result->>'phase' <> 'backfilled' or (v_result->>'mismatchRows')::integer = 0 then
    raise exception 'source mutation was not detected: %', v_result;
  end if;
  begin
    perform public.assert_fundamentals_progress_current_candidate_retirement(0);
    raise exception 'retirement passed after source mutation';
  exception when sqlstate 'PT409' then null; end;
  select public.rollback_fundamentals_progress_current_candidate_cutover(0) into v_result;
  if v_result->>'phase' <> 'rolled_back' then raise exception 'rollback failed: %', v_result; end if;
  perform public.backfill_fundamentals_progress_current_candidate(0);
  select public.audit_fundamentals_progress_current_candidate(0) into v_result;
  if v_result->>'phase' <> 'verified' then raise exception 'repair audit failed: %', v_result; end if;
end $test$;

reset role;
do $test$
declare v_event_count integer;
begin
  select count(*) into v_event_count
    from public.learning_events
   where user_id = '80808080-8080-4808-8080-808080808080'
     and learning_context->>'unitId' = 'fundamentals.cutover-guard';
  if v_event_count <> 1 then raise exception 'events-only source was not retained'; end if;
  if not exists (
    select 1 from public.fundamentals_progress_current_candidate c
     where c.user_id = '80808080-8080-4808-8080-808080808080'
       and c.unit_id = 'fundamentals.cutover-guard'
       and c.source_watermarks->>'events' = '1'
  ) then
    raise exception 'events-only candidate watermark missing';
  end if;
end $test$;

-- A separate connection holding the cutover lock must prevent audit from
-- observing a moving source. The timeout is intentional and bounded.
select dblink_connect(
  'cutover_guard_lock',
  'host=database port=5432 dbname=kaq_data user=supabase_auth_admin password=integration-only'
);
select dblink_exec(
  'cutover_guard_lock',
  $$begin; do $lock$ begin perform pg_advisory_xact_lock(hashtextextended('fundamentals:current-candidate:cutover', 207007)); end $lock$;$$
);
set role service_role;
select set_config('request.jwt.claim.role', 'service_role', false);
select set_config('statement_timeout', '100ms', false);
do $test$
begin
  begin
    perform public.audit_fundamentals_progress_current_candidate(0);
    raise exception 'audit ignored a lock held by another connection';
  exception when sqlstate '57014' then null;
  end;
end $test$;
select dblink_exec('cutover_guard_lock', 'commit');
select dblink_disconnect('cutover_guard_lock');
select set_config('statement_timeout', '0', false);
select public.audit_fundamentals_progress_current_candidate(0);
reset role;

-- An actual legacy DML must wait on the same lock. After the owner commits,
-- audit must observe the source change before the explicit repair.
select dblink_connect(
  'cutover_guard_dml',
  'host=database port=5432 dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=cutover_guard_dml'
);
begin;
select pg_advisory_xact_lock(hashtextextended('fundamentals:current-candidate:cutover', 207007));
select dblink_send_query(
  'cutover_guard_dml',
  $$update public.fundamentals_unit_progress
       set revision = revision + 1
     where user_id = '78787878-7878-4787-8787-787878787878'
       and unit_id = 'fundamentals.cutover-guard'$$
);
