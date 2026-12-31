
select public.assert_fundamentals_progress_current_candidate_retirement(0);
drop table public.fundamentals_unit_progress;
set role authenticated;
select set_config('request.jwt.claim.sub', '78787878-7878-4787-8787-787878787878', false);
do $candidate_load$
declare
  v_rows jsonb;
begin
  select public.load_fundamentals_progress_current_candidate(0) into v_rows;
  if not exists (
    select 1 from jsonb_array_elements(v_rows) row_value
     where row_value->'snapshot'->'answers'->'checkpoints'->'guard-question'->>0 = 'choice-a'
  ) then
    raise exception 'candidate-only checkpoint answer was not readable after legacy removal: %', v_rows;
  end if;
end $candidate_load$;
reset role;

savepoint reset_after_retirement_probe;
select set_config('request.jwt.claim.sub', '78787878-7878-4787-8787-787878787878', false);
insert into public.exam_sessions(
  user_id, exam_id, start_hash, certification_id, source_version,
  question_order, legacy_import
) values (
  '78787878-7878-4787-8787-787878787878',
  '78787878-7878-4787-8787-787878787870',
  extensions.digest('reset-exam', 'sha256'), 'reset-exam', 'reset-v1', '[]'::jsonb, true
);
insert into public.exam_responses(user_id, exam_id, question_key, selected, duration_ms)
values ('78787878-7878-4787-8787-787878787878', '78787878-7878-4787-8787-787878787870', 'q1', '[]'::jsonb, 0);
insert into public.earned_certifications(user_id, certification_id)
values ('78787878-7878-4787-8787-787878787878', 'reset-cert');
insert into public.assessment_answers(user_id, assessment_id, answer)
values ('78787878-7878-4787-8787-787878787878', 'reset-assessment', 1);
insert into public.migration_manifests(
  user_id, manifest_id, source_name, source_schema_version, source_fingerprint, declared_rows
) values (
  '78787878-7878-4787-8787-787878787878',
  '78787878-7878-4787-8787-787878787871', 'profile-local-storage', 1,
  repeat('a', 64), 1
);
insert into public.roadmap_profiles(user_id, revision)
values ('78787878-7878-4787-8787-787878787878', 1);
select public.reset_my_learning_data(0);
do $reset_contract$
begin
  if exists (select 1 from public.exam_sessions where user_id = '78787878-7878-4787-8787-787878787878')
     or exists (select 1 from public.earned_certifications where user_id = '78787878-7878-4787-8787-787878787878')
     or exists (select 1 from public.assessment_answers where user_id = '78787878-7878-4787-8787-787878787878')
     or exists (select 1 from public.migration_manifests where user_id = '78787878-7878-4787-8787-787878787878')
     or exists (select 1 from public.roadmap_profiles where user_id = '78787878-7878-4787-8787-787878787878') then
    raise exception 'retired reset did not preserve the established deletion contract';
  end if;
end $reset_contract$;
rollback to reset_after_retirement_probe;
select set_config('request.jwt.claim.sub', '', false);

do $postflight$
declare
  before_report jsonb;
  after_report jsonb;
  v_generation bigint;
begin
  if to_regclass('public.fundamentals_unit_progress') is not null then
    raise exception 'legacy progress table remains after retirement';
  end if;
  if to_regclass('public.fundamentals_final_sessions') is null
     or to_regclass('public.learning_events') is null
     or to_regclass('public.learning_state') is null then
    raise exception 'required history/state table was removed';
  end if;
  for v_generation in select h.generation from retirement_history_counts h order by h.generation loop
    select h.report into before_report from retirement_history_counts h where h.generation = v_generation;
    select public.audit_fundamentals_progress_current_candidate_totals(v_generation) into after_report;
    if before_report->>'finalRows' <> after_report->>'finalRows'
       or before_report->>'eventRows' <> after_report->>'eventRows'
       or before_report->>'orphanEventRows' <> after_report->>'orphanEventRows' then
      raise exception 'history counts changed during retirement for generation %', v_generation;
    end if;
  end loop;
end $postflight$;
commit;
select 'all-generation retirement: lock, audit, legacy DROP, final/events preservation verified' as verification;
