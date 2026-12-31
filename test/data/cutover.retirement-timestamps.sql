  perform set_config('request.jwt.claim.role', 'service_role', false);
  -- A checkpoint answer may exist only on the candidate side while the old
  -- source has no equivalent selection. Backfill must preserve it and the
  -- normal candidate load must expose the same value to the client.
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
  select public.backfill_fundamentals_progress_current_candidate(0) into v_result;
  if v_result->>'phase' <> 'backfilled' then
    raise exception 'candidate-only answer backfill failed: %', v_result;
  end if;
  set local role postgres;
  select jsonb_build_array(jsonb_build_object('snapshot', snapshot))
    into v_result
    from public.fundamentals_progress_current_candidate
   where user_id = '78787878-7878-4787-8787-787878787878'
     and unit_id = 'fundamentals.cutover-guard';
  reset role;
  if not exists (
    select 1 from jsonb_array_elements(v_result) row_value
     where row_value->'snapshot'->'answers'->'checkpoints'->'guard-question'->>0 = 'choice-a'
  ) then
    raise exception 'candidate-only checkpoint answer was lost during backfill: %', v_result;
  end if;
  -- The final response payload is part of the source snapshot.  Tampering
  -- with it must be observable even when progress/watermarks still match.
  set local role postgres;
  update public.fundamentals_progress_current_candidate
     set snapshot = jsonb_set(
       snapshot,
       '{legacy,sourceSnapshot,answers}',
       '{"final":{}}'::jsonb,
       true
     )
   where user_id = '78787878-7878-4787-8787-787878787878'
     and unit_id = 'fundamentals.cutover-guard';
  reset role;
  select public.audit_fundamentals_progress_current_candidate(0) into v_result;
  if (v_result->>'mismatchRows')::integer = 0 then
    raise exception 'audit ignored a changed final response payload';
  end if;
  select public.backfill_fundamentals_progress_current_candidate(0) into v_result;
  select public.audit_fundamentals_progress_current_candidate(0) into v_result;
  if v_result->>'phase' <> 'verified' or v_result->>'mismatchRows' <> '0' then
    raise exception 'final response repair did not restore audit equality: %', v_result;
  end if;
  select public.assert_fundamentals_progress_current_candidate_retirement(0) into v_result;
  if v_result->>'dropAllowedInRehearsal' <> 'true' then
    raise exception 'verified retirement gate did not open: %', v_result;
  end if;
end $test$;
reset role;
begin;
set local role service_role;
select set_config('request.jwt.claim.role', 'service_role', true);
do $retirement_timestamp_test$
declare v_result jsonb;
begin
  select public.retire_fundamentals_progress_current_candidate(0) into v_result;
  if v_result->>'phase' <> 'retired' then
    raise exception 'retirement did not complete after timestamp audit: %', v_result;
  end if;
  if to_regclass('public.fundamentals_unit_progress') is not null then
    raise exception 'retirement left the legacy progress source present';
  end if;
end $retirement_timestamp_test$;
