do $test$
declare v_generation bigint; v_result jsonb;
begin
  select public.initialize_learning_state() into v_generation;
  select public.resolve_fundamentals_final_draft('fundamentals.resume-orphan', v_generation)
    into v_result;
  if v_result->>'status' <> 'inconsistent'
    or jsonb_array_length(v_result->'candidates') <> 1
    or v_result->'candidates'->0->>'progressState' <> 'missing' then
    raise exception 'orphan draft was hidden instead of reported: %', v_result;
  end if;
  select public.resolve_fundamentals_final_draft('fundamentals.Resume_TEST', v_generation)
    into v_result;
  if v_result->>'status' <> 'none' then
    raise exception 'compatible unit id was rejected: %', v_result;
  end if;
end $test$;

reset role;
set local role authenticated;
select set_config(
  'request.jwt.claims',
  jsonb_build_object('sub', '99999999-9999-4999-8999-999999999999', 'role', 'authenticated')::text,
  true
);
do $test$
declare v_generation bigint; v_result jsonb;
begin
  select public.initialize_learning_state() into v_generation;
  select public.resolve_fundamentals_final_draft('fundamentals.resume-test', v_generation)
    into v_result;
  if v_result->>'status' <> 'none' then
    raise exception 'another owner saw a draft: %', v_result;
  end if;
end $test$;

reset role;
set local role authenticated;
select set_config(
  'request.jwt.claims',
  jsonb_build_object('sub', '88888888-8888-4888-8888-888888888888', 'role', 'authenticated')::text,
  true
);
do $test$
declare v_new_generation bigint; v_result jsonb;
begin
  select public.reset_my_learning_data(0) into v_new_generation;
  begin
    perform public.resolve_fundamentals_final_draft('fundamentals.resume-test', 0);
    raise exception 'old generation was accepted after reset';
  exception when sqlstate 'PT409' then null;
  end;
  select public.resolve_fundamentals_final_draft('fundamentals.resume-test', v_new_generation)
    into v_result;
  if v_result->>'status' <> 'none' then
    raise exception 'reset left a draft candidate: %', v_result;
  end if;
end $test$;

reset role;
commit;

begin;
set local role authenticated;
select set_config(
  'request.jwt.claims',
  jsonb_build_object('sub', '7e777777-7777-4777-8777-777777777777', 'role', 'authenticated')::text,
  true
);
select public.initialize_learning_state();
select public.record_fundamentals_step(
  'fundamentals.resume-race', repeat('a', 64), 'slide', 'resume-slide-1', null,
  0, 0, 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb4'
);
select public.start_fundamentals_final(
  'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa4', 'fundamentals.resume-race', repeat('a', 64), 1, 0
);
commit;
