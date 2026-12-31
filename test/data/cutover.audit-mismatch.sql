do $test$
declare v_result jsonb;
begin
  select public.audit_fundamentals_progress_current_candidate(0) into v_result;
  if (v_result->>'mismatchRows')::integer = 0 then
    raise exception 'audit did not block before backfill: %', v_result;
  end if;
  begin
    perform public.assert_fundamentals_progress_current_candidate_retirement(0);
    raise exception 'retirement passed before backfill';
  exception when sqlstate 'PT409' then null; end;
  begin
    perform public.retire_fundamentals_progress_current_candidate(0);
    raise exception 'formal retirement passed before backfill';
  exception when sqlstate 'PT409' then null; end;
  if to_regclass('public.fundamentals_unit_progress') is null then
    raise exception 'failed retirement did not roll back the legacy source';
  end if;
  select public.backfill_fundamentals_progress_current_candidate(0) into v_result;
  if v_result->>'phase' <> 'backfilled' or v_result->>'sourceRows' <> '3' then
    raise exception 'backfill result is invalid: %', v_result;
  end if;
  set local role postgres;
  if not exists (
    select 1
      from public.fundamentals_progress_current_candidate candidate
      join public.fundamentals_final_sessions session
        on session.user_id = candidate.user_id
       and session.unit_id = candidate.unit_id
       and session.content_version = 'guard-v1'
       and session.passed
     where candidate.user_id = '78787878-7878-4787-8787-787878787878'
       and candidate.unit_id = 'fundamentals.cutover-guard'
       and candidate.snapshot->'legacy'->'sourceSnapshot'->'byVersion'->'guard-v1'->>'passedAt'
         = to_char(session.submitted_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"')
  ) then
    raise exception 'backfill did not preserve a passedAt timestamp in canonical UTC ISO format';
  end if;
  reset role;
  select public.audit_fundamentals_progress_current_candidate(0) into v_result;
  if v_result->>'phase' <> 'verified' or v_result->>'mismatchRows' <> '0' then
    raise exception 'clean audit did not verify: %', v_result;
  end if;
  -- A published version added after the legacy row must initialize only that
  -- version while preserving the existing version and advancing the CAS.
  -- The internal seed function is intentionally not executable by postgres or
  -- service_role. Exercise the authenticated wrapper used by the client.
  set local role authenticated;
  perform set_config('request.jwt.claim.sub', '78787878-7878-4787-8787-787878787878', false);
  perform set_config('request.jwt.claim.role', 'authenticated', false);
  select public.ensure_fundamentals_progress_current_candidate_for_current_user(
    'fundamentals.cutover-guard', 'guard-v2', 0
  ) into v_result;
  if v_result->'snapshot'->'legacy'->'sourceSnapshot'->'byVersion'->'guard-v2' is null then
    raise exception 'published new version was not initialized: %', v_result;
  end if;
  if v_result->>'revision' <> '2' then
    raise exception 'new version initialization did not advance candidate revision: %', v_result;
  end if;
  begin
    perform public.ensure_fundamentals_progress_current_candidate_for_current_user(
      'fundamentals.cutover-guard', 'unknown-version', 0
    );
    raise exception 'unknown published version was accepted';
  exception when sqlstate '22023' then null; end;
  -- A summary request containing an untouched published unit must return the
  -- zero-progress row instead of dropping that unit from the dashboard.
  reset role;
  set role authenticated;
  perform set_config('request.jwt.claim.sub', '78787878-7878-4787-8787-787878787878', false);
  select public.load_fundamentals_progress_current_candidate_summaries(
    '[{"unitId":"fundamentals.cutover-guard","contentVersion":"guard-v1"},{"unitId":"fundamentals.summary-unstarted","contentVersion":"summary-v1"}]'::jsonb,
    0
  ) into v_result;
  if jsonb_array_length(v_result) <> 2 then
    raise exception 'summary omitted an untouched unit: %', v_result;
  end if;
  if not exists (
    select 1 from jsonb_array_elements(v_result) item
     where item->>'unitId' = 'fundamentals.summary-unstarted'
       and (item->>'completedSlides')::integer = 0
       and (item->>'totalSlides')::integer = 1
  ) then
    raise exception 'untouched unit summary was not zero-progress: %', v_result;
  end if;
  if not exists (
    select 1 from jsonb_array_elements(v_result) item
     where item->>'unitId' = 'fundamentals.cutover-guard'
       and item->>'passedAt' is not null
  ) then
    raise exception 'summary lost the earlier passedAt after a later failed final: %', v_result;
  end if;
  set role service_role;
