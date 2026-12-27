do $test$
declare v_shadow_count integer; v_dirty_count integer;
begin
  select count(*) into v_shadow_count from public.fundamentals_progress_shadow
   where user_id = '90909090-9090-4090-8090-909090909090'
     and unit_id = 'fundamentals.formal-shadow';
  select count(*) into v_dirty_count from public.fundamentals_progress_shadow_dirty
   where user_id = '90909090-9090-4090-8090-909090909090'
     and unit_id = 'fundamentals.formal-shadow';
  if not exists (select 1 from public.fundamentals_progress_shadow
    where user_id = '90909090-9090-4090-8090-909090909090'
      and unit_id = 'fundamentals.formal-shadow' and generation = 1)
     or exists (select 1 from public.fundamentals_progress_shadow_dirty
       where user_id = '90909090-9090-4090-8090-909090909090'
         and unit_id = 'fundamentals.formal-shadow') then
    raise exception 'audit did not preserve current generation progress: shadow %, dirty %', v_shadow_count, v_dirty_count;
  end if;
end $test$;

do $test$
declare v_old_generation bigint; v_new_generation bigint; v_rows jsonb;
begin
  select generation into v_old_generation from public.learning_state
   where user_id = '90909090-9090-4090-8090-909090909090';
  select public.reset_my_learning_data(v_old_generation) into v_new_generation;
  select public.load_fundamentals_progress_shadow(v_new_generation) into v_rows;
  if v_rows <> '[]'::jsonb then raise exception 'reset left formal shadow row: %', v_rows; end if;
  begin
    perform public.load_fundamentals_progress_shadow(v_old_generation);
    raise exception 'stale generation was accepted after formal shadow reset';
  exception when sqlstate 'PT409' then null;
  end;
end $test$;
rollback;
select 'formal shadow: complete source audit, corruption repair, dirty/shadow-only union cleanup, lock_timeout restoration, owner boundary, mixed-version review, and reset verified.' as verification;
