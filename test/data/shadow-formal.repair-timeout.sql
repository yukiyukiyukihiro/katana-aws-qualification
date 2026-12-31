set local role authenticated;

reset role;
do $test$
declare v_audit jsonb;
begin
  update public.fundamentals_progress_shadow
     set snapshot = jsonb_set(snapshot, '{answers,final,93939393-9393-4393-8393-939393939393,catalogHash}', '"00"')
   where user_id = '90909090-9090-4090-8090-909090909090'
     and unit_id = 'fundamentals.formal-shadow';
  select public.audit_fundamentals_progress_shadow(
    '90909090-9090-4090-8090-909090909090', 'fundamentals.formal-shadow', 0
  ) into v_audit;
  if v_audit->>'differenceDetected' <> 'true'
     or v_audit->>'repaired' <> 'true'
     or v_audit->>'snapshotMatches' <> 'true'
     or v_audit->>'finalSessionsMatch' <> 'true'
     or v_audit->>'retryPerformed' <> 'true' then
    raise exception 'catalog hash corruption was not repaired: %', v_audit;
  end if;
end $test$;

reset role;
do $test$
declare v_audit jsonb;
begin
  update public.fundamentals_progress_shadow
     set generation = 1
   where user_id = '90909090-9090-4090-8090-909090909090'
     and unit_id = 'fundamentals.formal-shadow';
  select public.audit_fundamentals_progress_shadow(
    '90909090-9090-4090-8090-909090909090', 'fundamentals.formal-shadow', 0
  ) into v_audit;
  if v_audit->>'differenceDetected' <> 'true'
     or v_audit->>'repaired' <> 'true'
     or v_audit->>'shadowGeneration' <> '0'
     or v_audit->>'snapshotMatches' <> 'true' then
    raise exception 'shadow generation mismatch was not repaired: %', v_audit;
  end if;
end $test$;

set local lock_timeout = '7s';
update public.fundamentals_unit_progress
   set revision = 3
 where user_id = '90909090-9090-4090-8090-909090909090'
   and unit_id = 'fundamentals.formal-shadow' and content_version = 'v1';
do $test$
begin
  if current_setting('lock_timeout') <> '7s' then
    raise exception 'shadow trigger did not restore caller lock_timeout: %', current_setting('lock_timeout');
  end if;
end $test$;
set local lock_timeout = '0';

set local lock_timeout = '100ms';
update public.fundamentals_unit_progress
   set revision = 4
 where user_id = '90909090-9090-4090-8090-909090909090'
   and unit_id = 'fundamentals.formal-shadow' and content_version = 'v1';
do $test$
begin
  if current_setting('lock_timeout') <> '100ms' then
    raise exception 'shadow trigger extended caller lock_timeout: %', current_setting('lock_timeout');
  end if;
end $test$;
set local lock_timeout = '0';

reset role;
insert into public.fundamentals_unit_progress(
  user_id, unit_id, content_version, completed_slide_ids, revision
) values (
  '90909090-9090-4090-8090-909090909090', 'fundamentals.formal-shadow', 'v2',
  '["formal-slide-2"]'::jsonb, 1
);
reset role;
set local role authenticated;
