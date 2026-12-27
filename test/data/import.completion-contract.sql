
reset role;
do $test$
begin
  if not exists (
    select 1 from public.fundamentals_final_sessions
    where user_id = '88888888-8888-4888-8888-888888888888'
      and session_id = '82222222-2222-4222-8222-222222222222'
      and state = 'submitted' and score = 10 and required_score = 10 and passed
  ) then
    raise exception 'submitted guest final was not server-rescored';
  end if;
  if (select count(*) from public.learning_events where user_id = '88888888-8888-4888-8888-888888888888') <> 14 then
    raise exception 'checkpoint and submitted final history was not recorded exactly once';
  end if;
  if not exists (
    select 1 from public.learning_events
    where user_id = '88888888-8888-4888-8888-888888888888'
      and event_id = '85555555-5555-4555-8555-555555555555'
      and answered_at = '2026-11-20T00:00:00Z'::timestamptz and duration_ms = 1200
  ) then
    raise exception 'checkpoint source timestamp or duration was not retained';
  end if;
  if (select count(distinct selection_polarity || ':' || required_choices::text)
    from public.learning_events
    where user_id = '88888888-8888-4888-8888-888888888888'
      and fundamentals_session_id = '82222222-2222-4222-8222-222222222222') <> 4 then
    raise exception 'all four answer forms were not retained';
  end if;
  if not exists (
    select 1 from public.learning_events
    where user_id = '88888888-8888-4888-8888-888888888888'
      and fundamentals_session_id = '82222222-2222-4222-8222-222222222222'
      and question_id = 'final-1' and answered_at = '2026-11-20T00:00:00Z'::timestamptz
  ) then
    raise exception 'submitted final did not retain selectedAt for history';
  end if;
  if not exists (
    select 1 from public.learning_events
    where user_id = '88888888-8888-4888-8888-888888888888'
      and fundamentals_session_id = '82222222-2222-4222-8222-222222222222'
      and question_id = 'final-11' and selected = '[]'::jsonb and not is_correct
  ) or not exists (
    select 1 from public.learning_events
    where user_id = '88888888-8888-4888-8888-888888888888'
      and fundamentals_session_id = '82222222-2222-4222-8222-222222222222'
      and question_id = 'final-12' and selected = '["a"]'::jsonb and not is_correct
  ) then
    raise exception 'unanswered or partial final selections were not imported as incorrect history';
  end if;
  if (select responses->'10'->'selected' from public.fundamentals_final_sessions
    where user_id = '88888888-8888-4888-8888-888888888888'
      and session_id = '82222222-2222-4222-8222-222222222222') is distinct from '[]'::jsonb
    or (select responses->'11'->'selected' from public.fundamentals_final_sessions
      where user_id = '88888888-8888-4888-8888-888888888888'
        and session_id = '82222222-2222-4222-8222-222222222222') is distinct from '["a"]'::jsonb then
    raise exception 'submitted final snapshot did not retain unanswered or partial selections';
  end if;
  if exists (
    select 1 from public.migration_items
    where user_id = '88888888-8888-4888-8888-888888888888'
      and manifest_id = '83333333-3333-4333-8333-333333333333'
  ) then
    raise exception 'active conflict partially imported the source row';
  end if;
end $test$;
rollback;
