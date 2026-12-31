
-- If the candidate answer is unavailable, the current loader must recover the
-- same question ID from the immutable learning event rather than a step ID.
set role postgres;
update public.fundamentals_progress_current_candidate
   set snapshot = jsonb_set(snapshot, '{answers,checkpoints}', '{}'::jsonb, true)
 where user_id = '78787878-7878-4787-8787-787878787878'
   and unit_id = 'fundamentals.cutover-guard';
reset role;
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"78787878-7878-4787-8787-787878787878","role":"authenticated"}', false);
do $checkpoint_fallback$
begin
  if public.load_fundamentals_checkpoint_selection_current_candidate(
       'fundamentals.cutover-guard', 'guard-v1', 'guard-question', 1, 'guard-v1', 0
     ) is distinct from '["choice-a"]'::jsonb then
    raise exception 'learning_events checkpoint fallback did not restore selection';
  end if;
end $checkpoint_fallback$;
reset role;

-- The shadow tables are migration-only. Once the candidate is authoritative,
-- removing them must not make the candidate/history read path empty.
-- Cleanup DDL is performed by the migration owner, not through a public RPC.
reset role;
do $cleanup$
begin
  if to_regclass('public.fundamentals_progress_shadow_dirty') is not null then
    execute 'drop table public.fundamentals_progress_shadow_dirty cascade';
  end if;
  if to_regclass('public.fundamentals_progress_shadow') is not null then
    execute 'drop table public.fundamentals_progress_shadow cascade';
  end if;
end $cleanup$;
reset role;
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"78787878-7878-4787-8787-787878787878","role":"authenticated"}', false);
do $shadow_cleanup$
declare
  v_rows jsonb;
begin
  select public.load_fundamentals_progress_current_candidate(0) into v_rows;
  if not exists (
    select 1 from jsonb_array_elements(v_rows) row_value
     where row_value->>'unitId' = 'fundamentals.cutover-guard'
       and row_value->'snapshot'->'legacy'->'finalSessions'->'77777777-7777-4777-8777-777777777777'->>'state' = 'submitted'
  ) then
    raise exception 'candidate read failed after migration-only shadow cleanup';
  end if;
end $shadow_cleanup$;
reset role;
select 'retirement commit: final audit, legacy DROP, candidate and history preservation verified' as verification;
