do $test$
declare v_rows jsonb;
begin
  select public.load_fundamentals_progress_shadow(0) into v_rows;
  if v_rows->0->'snapshot'->>'status' <> 'needs_review' or
     v_rows->0->'snapshot'->'reached' <> '[]'::jsonb or
     v_rows->0->'snapshot'->'byVersion'->'v1'->>'revision' <> '4' or
     v_rows->0->'snapshot'->'byVersion'->'v2'->>'revision' <> '1' then
    raise exception 'mixed versions were merged instead of held: %', v_rows;
  end if;
end $test$;

reset role;
delete from public.fundamentals_unit_progress
 where user_id = '90909090-9090-4090-8090-909090909090'
   and unit_id = 'fundamentals.formal-shadow';
delete from public.fundamentals_final_sessions
 where user_id = '90909090-9090-4090-8090-909090909090'
   and unit_id = 'fundamentals.formal-shadow';
reset role;
set local role authenticated;
do $test$
declare v_rows jsonb;
begin
  select public.load_fundamentals_progress_shadow(0) into v_rows;
  if v_rows <> '[]'::jsonb then raise exception 'delete left formal shadow row: %', v_rows; end if;
end $test$;

reset role;
insert into public.fundamentals_progress_shadow_dirty(user_id, unit_id, generation, reason)
values ('90909090-9090-4090-8090-909090909090', 'fundamentals.formal-dirty-only', 0, 'refresh_failed');
insert into public.fundamentals_progress_shadow(user_id, unit_id, generation, revision, snapshot)
values ('90909090-9090-4090-8090-909090909090', 'fundamentals.formal-shadow-only', 0, 1,
  '{"status":"active","answers":{"final":{}}}'::jsonb);
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', '90909090-9090-4090-8090-909090909090', 'role', 'service_role')::text, true);
do $test$
declare v_audit jsonb;
begin
  select public.audit_fundamentals_progress_shadow_all(
    '90909090-9090-4090-8090-909090909090', 0
  ) into v_audit;
  if v_audit->>'unitCount' <> '2' or v_audit->>'differenceCount' <> '2'
     or v_audit->>'repairedCount' <> '2' or v_audit->>'unresolvedCount' <> '0' then
    raise exception 'union audit did not repair dirty/shadow-only keys: %', v_audit;
  end if;
end $test$;
insert into public.fundamentals_progress_shadow_dirty(user_id, unit_id, generation, reason)
values ('90909090-9090-4090-8090-909090909090', 'fundamentals.formal-dirty-only', 0, 'refresh_failed');
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', '90909090-9090-4090-8090-909090909090', 'role', 'authenticated')::text, true);
set local role authenticated;
do $test$
begin
  perform public.audit_fundamentals_progress_shadow_all(
    '90909090-9090-4090-8090-909090909090', 0
  );
  raise exception 'authenticated audit_all unexpectedly succeeded';
exception when sqlstate '42501' then null;
end $test$;
reset role;
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', '90909090-9090-4090-8090-909090909090', 'role', 'anon')::text, true);
set local role anon;
do $test$
begin
  perform public.audit_fundamentals_progress_shadow_all(
    '90909090-9090-4090-8090-909090909090', 0
  );
  raise exception 'anon audit_all unexpectedly succeeded';
exception when insufficient_privilege then null;
end $test$;
reset role;
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', '90909090-9090-4090-8090-909090909090', 'role', 'service_role')::text, true);
set local role authenticated;
do $test$
declare v_rows jsonb;
begin
  select public.load_fundamentals_progress_shadow(0) into v_rows;
  if not exists (select 1 from jsonb_array_elements(v_rows) item
    where item->>'unitId' = 'fundamentals.formal-dirty-only'
      and item->'snapshot'->>'status' = 'dirty') then
    raise exception 'dirty-only unit disappeared from load: %', v_rows;
  end if;
end $test$;
reset role;

do $test$
declare v_audit jsonb; v_rows jsonb;
begin
  insert into public.fundamentals_unit_progress(
    user_id, unit_id, content_version, completed_slide_ids, completed_checkpoint_ids, revision
  ) values (
    '90909090-9090-4090-8090-909090909090', 'fundamentals.formal-shadow', 'v1',
    '["formal-slide-1"]'::jsonb, '[]'::jsonb, 10
  ) on conflict (user_id, unit_id, content_version) do update set
    completed_slide_ids = excluded.completed_slide_ids, revision = excluded.revision;
  update public.learning_state
     set generation = 1
   where user_id = '90909090-9090-4090-8090-909090909090';
  insert into public.fundamentals_progress_shadow(user_id, unit_id, generation, revision, snapshot)
  values ('90909090-9090-4090-8090-909090909090', 'fundamentals.formal-shadow', 0, 9,
    '{"status":"stale"}'::jsonb);
  insert into public.fundamentals_progress_shadow_dirty(user_id, unit_id, generation, reason, revision)
  values ('90909090-9090-4090-8090-909090909090', 'fundamentals.formal-dirty-only', 0, 'refresh_failed', 0);
  insert into public.fundamentals_progress_shadow_dirty(user_id, unit_id, generation, reason, revision)
  values ('90909090-9090-4090-8090-909090909090', 'fundamentals.formal-shadow', 1, 'refresh_failed', 0)
  on conflict (user_id, unit_id) do update set generation = excluded.generation, revision = excluded.revision;
  perform set_config('request.jwt.claims', jsonb_build_object(
    'sub', '90909090-9090-4090-8090-909090909090', 'role', 'service_role')::text, true);
  set local role service_role;
  select public.audit_fundamentals_progress_shadow_all(
    '90909090-9090-4090-8090-909090909090', 1
  ) into v_audit;
  if v_audit->>'staleShadowRemoved' <> '1'
     or v_audit->>'staleDirtyRemoved' <> '1' then
    raise exception 'audit did not remove only stale generations: %', v_audit;
  end if;
end $test$;
reset role;
