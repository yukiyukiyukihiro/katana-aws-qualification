do $test$
declare v_query jsonb := jsonb_build_object('range',jsonb_build_object('from',null,'to','2026-03-10T00:00:00Z','timezone','UTC'),'certificationIds',null,'categories',null,'modes',null,'contexts',null,'formats',null,'polarities',null,'revisions',null,'unitIds',null);
begin
  if public.dashboard_summary(v_query,0)->'total'->>'answered' <> '1' then raise exception 'dashboard owner isolation failed'; end if;
  if exists (select 1 from public.dashboard_settings where user_id = 'a1111111-1111-4111-8111-111111111111') then raise exception 'dashboard settings RLS failed'; end if;
end $test$;

reset role;
set local role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub','a1111111-1111-4111-8111-111111111111','role','authenticated')::text, true);
select public.reset_my_learning_data(0);
do $test$
begin
  if public.load_dashboard_settings(1)->>'revision' <> '1' then raise exception 'learning reset removed dashboard settings'; end if;
end $test$;
reset role;
delete from auth.users where id = 'a1111111-1111-4111-8111-111111111111';
do $test$
begin
  if exists (select 1 from public.dashboard_settings where user_id = 'a1111111-1111-4111-8111-111111111111') then raise exception 'account deletion did not cascade dashboard settings'; end if;
end $test$;

rollback;
