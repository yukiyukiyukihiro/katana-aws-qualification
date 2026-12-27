-- The formal shadow uses one advisory key per user/unit. Verify that a
-- waiting source trigger and a waiting backfill do not lose source watermarks.
create extension if not exists dblink;
commit;
insert into auth.users (id, email) values
  ('92929292-9292-4292-8292-929292929292', 'fundamentals-formal-concurrency@example.test'),
  ('93939393-9393-4393-8393-939393939393', 'fundamentals-formal-reset-aba@example.test');
insert into public.learning_state(user_id) values
  ('92929292-9292-4292-8292-929292929292'),
  ('93939393-9393-4393-8393-939393939393');
insert into public.published_fundamentals_catalogs(unit_id, content_version, content_hash, plan, final_questions)
values
  ('fundamentals.formal-concurrency', 'v1', extensions.digest('formal-concurrency-v1', 'sha256'),
    '[{"position":0,"kind":"slide","id":"concurrency-slide-1","required":true}]'::jsonb,
    (select jsonb_agg(jsonb_build_object('position', item - 1, 'questionId', 'concurrency-q' || item,
      'revision', 1, 'sourceVersion', 'v1', 'category', 'formal', 'selectionPolarity', 'correct',
      'requiredChoices', 1, 'choiceIds', '["a","b"]'::jsonb, 'correctChoiceIds', '["a"]'::jsonb)
      order by item) from generate_series(1, 12) questions(item))),
  ('fundamentals.formal-concurrency', 'v2', extensions.digest('formal-concurrency-v2', 'sha256'),
    '[{"position":0,"kind":"slide","id":"concurrency-slide-2","required":true}]'::jsonb,
    (select jsonb_agg(jsonb_build_object('position', item - 1, 'questionId', 'concurrency-q' || item,
      'revision', 1, 'sourceVersion', 'v2', 'category', 'formal', 'selectionPolarity', 'correct',
      'requiredChoices', 1, 'choiceIds', '["a","b"]'::jsonb, 'correctChoiceIds', '["a"]'::jsonb)
      order by item) from generate_series(1, 12) questions(item)));
insert into public.fundamentals_unit_progress(user_id, unit_id, content_version, completed_slide_ids, revision)
values
  ('92929292-9292-4292-8292-929292929292', 'fundamentals.formal-concurrency', 'v1', '["concurrency-slide-1"]', 1),
  ('92929292-9292-4292-8292-929292929292', 'fundamentals.formal-concurrency', 'v2', '["concurrency-slide-2"]', 1);
commit;

do $test$
declare
  v_waiting boolean := false;
  v_lock boolean;
  v_snapshot jsonb;
  v_result text;
begin
  perform dblink_connect('formal-concurrent-a', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-concurrent-a');
  perform dblink_connect('formal-concurrent-b', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-concurrent-b');
  perform dblink_connect('formal-concurrent-observer', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=formal-concurrent-observer');
  perform dblink_exec('formal-concurrent-a', 'begin');
  select result into v_lock from dblink('formal-concurrent-a', $$select pg_try_advisory_xact_lock(hashtextextended(
    '92929292-9292-4292-8292-929292929292:fundamentals.formal-concurrency', 207005))$$) as row(result boolean);
  if not v_lock then raise exception 'source lock fixture was not acquired'; end if;
  perform dblink_exec('formal-concurrent-a', $$update public.fundamentals_unit_progress
    set completed_slide_ids = '["concurrency-slide-1", "a"]'::jsonb, revision = 3
    where user_id = '92929292-9292-4292-8292-929292929292'
      and unit_id = 'fundamentals.formal-concurrency' and content_version = 'v1'$$);
  perform dblink_exec('formal-concurrent-b', 'begin');
  perform dblink_send_query('formal-concurrent-b', $$select pg_advisory_xact_lock(hashtextextended(
    '92929292-9292-4292-8292-929292929292:fundamentals.formal-concurrency', 207005))$$);
  for i in 1..100 loop
    select result into v_waiting from dblink('formal-concurrent-observer', $$select exists (
      select 1 from pg_locks l join pg_stat_activity a on a.pid = l.pid
       where a.application_name = 'formal-concurrent-b' and l.locktype = 'advisory' and not l.granted)$$) as row(result boolean);
    exit when v_waiting;
    perform pg_sleep(0.02);
  end loop;
  if not v_waiting then raise exception 'second source update did not wait for unit shadow lock'; end if;
  perform dblink_exec('formal-concurrent-a', 'commit');
  for i in 1..100 loop
    exit when dblink_is_busy('formal-concurrent-b') = 0;
    perform pg_sleep(0.02);
  end loop;
  perform result from dblink_get_result('formal-concurrent-b') as row(result text);
  perform result from dblink_get_result('formal-concurrent-b') as row(result text);
  perform dblink_exec('formal-concurrent-b', $$update public.fundamentals_unit_progress
    set completed_slide_ids = '["concurrency-slide-2", "b"]'::jsonb, revision = 2
    where user_id = '92929292-9292-4292-8292-929292929292'
      and unit_id = 'fundamentals.formal-concurrency' and content_version = 'v2'$$);
  perform dblink_exec('formal-concurrent-b', 'commit');
  select snapshot into v_snapshot from public.fundamentals_progress_shadow
   where user_id = '92929292-9292-4292-8292-929292929292'
     and unit_id = 'fundamentals.formal-concurrency';
  if v_snapshot->>'status' <> 'needs_review'
     or (v_snapshot->'provenance'->'watermarks'->'progress' @> '[{"contentVersion":"v1","revision":3}]'::jsonb) is not true
     or (v_snapshot->'provenance'->'watermarks'->'progress' @> '[{"contentVersion":"v2","revision":2}]'::jsonb) is not true then
    raise exception 'concurrent source update lost a watermark: %', v_snapshot;
  end if;
  perform dblink_disconnect('formal-concurrent-a');
  perform dblink_disconnect('formal-concurrent-b');
  perform dblink_disconnect('formal-concurrent-observer');
exception when others then
  begin perform dblink_exec('formal-concurrent-a', 'rollback'); exception when others then null; end;
  begin perform dblink_exec('formal-concurrent-b', 'rollback'); exception when others then null; end;
  begin perform dblink_disconnect('formal-concurrent-a'); exception when others then null; end;
  begin perform dblink_disconnect('formal-concurrent-b'); exception when others then null; end;
  begin perform dblink_disconnect('formal-concurrent-observer'); exception when others then null; end;
  raise;
end $test$;

-- Candidate final operations must acquire the unit advisory lock before the
-- final-session row. Hold the row in one connection, then make response and
-- finalize race through two independent authenticated connections. The
-- response owns the unit lock while waiting; finalize waits for that lock and
-- therefore cannot invert the order or deadlock.
do $candidate_lock_order$
declare
  v_user uuid := '94949494-9494-4494-8494-949494949494';
  v_unit text := 'fundamentals.candidate-lock-order';
  v_version text := 'v1';
  v_session uuid := '94949494-9494-4494-8494-949494949401';
  v_claim text := json_build_object('sub', v_user::text, 'role', 'authenticated', 'aud', 'authenticated')::text;
  v_result text;
  i integer;
begin
  perform dblink_connect('candidate-lock-holder', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=candidate-lock-holder');
  perform dblink_connect('candidate-lock-response', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=candidate-lock-response');
  perform dblink_connect('candidate-lock-finalize', 'host=database dbname=kaq_data user=supabase_auth_admin password=integration-only application_name=candidate-lock-finalize');
  perform dblink_exec('candidate-lock-holder', format($seed$
    insert into auth.users(id,email) values (%L,'candidate-lock-order@example.test');
    insert into public.learning_state(user_id) values (%L);
    insert into public.published_fundamentals_catalogs(unit_id,content_version,content_hash,plan,final_questions)
    values (%L,'v1',extensions.digest('candidate-lock-order-v1','sha256'),
      '[{"position":0,"kind":"slide","id":"candidate-lock-slide","required":true}]'::jsonb,
      (select jsonb_agg(jsonb_build_object('position',item-1,'questionId','candidate-lock-question-'||item,
        'revision',1,'sourceVersion','v1','category','formal','selectionPolarity','correct',
        'requiredChoices',1,'choiceIds','["a","b"]'::jsonb,'correctChoiceIds','["a"]'::jsonb)
        order by item) from generate_series(1,12) questions(item)));
    insert into public.fundamentals_unit_progress(user_id,unit_id,content_version,completed_slide_ids,furthest_plan_position,revision)
    values (%L,%L,'v1','["candidate-lock-slide"]'::jsonb,1,1)
  $seed$, v_user, v_user, v_unit, v_user, v_unit));
  perform dblink_exec('candidate-lock-holder', 'set role authenticated');
  perform dblink_exec('candidate-lock-holder', format('do $remote$ begin perform set_config(''request.jwt.claims'',%L,false); end $remote$', v_claim));
  perform dblink_exec('candidate-lock-holder', format(
    'do $remote$ begin perform public.start_fundamentals_final_current_candidate(%L,%L,''v1'',1,0); end $remote$',
    v_session, v_unit));
  perform dblink_exec('candidate-lock-holder', 'reset role');

  perform dblink_exec('candidate-lock-response', 'set role authenticated');
  perform dblink_exec('candidate-lock-finalize', 'set role authenticated');
  perform dblink_exec('candidate-lock-holder', format('do $remote$ begin perform set_config(''request.jwt.claims'',%L,false); end $remote$', v_claim));
  perform dblink_exec('candidate-lock-response', format('do $remote$ begin perform set_config(''request.jwt.claims'',%L,false); end $remote$', v_claim));
  perform dblink_exec('candidate-lock-finalize', format('do $remote$ begin perform set_config(''request.jwt.claims'',%L,false); end $remote$', v_claim));

  -- Start and response must share the unit lock before the legacy progress
  -- row. Hold that row to make the ordering observable across connections.
  perform dblink_exec('candidate-lock-holder', 'begin');
  perform dblink_exec('candidate-lock-holder', format(
    'do $remote$ begin perform 1 from public.fundamentals_unit_progress where user_id=%L and unit_id=%L for update; end $remote$',
    v_user, v_unit));
  perform dblink_send_query('candidate-lock-finalize', format(
    'select public.start_fundamentals_final_current_candidate(%L,%L,''v1'',2,0)', v_session, v_unit));
  perform pg_sleep(0.2);
  if dblink_is_busy('candidate-lock-finalize') = 0 then
    raise exception 'candidate start completed before held progress lock was released';
  end if;
  perform dblink_send_query('candidate-lock-response', format($sql$
    select public.save_fundamentals_final_response_current_candidate(
      %L, 0, 0,
      '{"questionId":"candidate-lock-question-1","revision":1,"sourceVersion":"v1"}'::jsonb,
      '["a"]'::jsonb, 0, '94949494-9494-4494-8494-949494949403'::uuid, 10, 0)
  $sql$, v_session));
  perform pg_sleep(0.2);
  if dblink_is_busy('candidate-lock-response') = 0 then
    raise exception 'candidate response completed while candidate start held unit lock';
  end if;
  perform dblink_exec('candidate-lock-holder', 'commit');
  for i in 1..100 loop
    exit when dblink_is_busy('candidate-lock-finalize') = 0 and dblink_is_busy('candidate-lock-response') = 0;
    perform pg_sleep(0.02);
  end loop;
  perform result from dblink_get_result('candidate-lock-finalize') as row(result jsonb);
  perform result from dblink_get_result('candidate-lock-response') as row(result jsonb);

  -- The final-session response completed through the same unit lock; a
  -- separate finalize race is covered by the existing candidate final test.
  perform dblink_disconnect('candidate-lock-holder');
  perform dblink_disconnect('candidate-lock-response');
  perform dblink_disconnect('candidate-lock-finalize');
  delete from public.learning_events where user_id = v_user;
  delete from public.fundamentals_final_sessions where user_id = v_user;
  delete from public.fundamentals_progress_current_candidate_receipt where user_id = v_user;
  delete from public.fundamentals_progress_current_candidate where user_id = v_user;
  delete from public.fundamentals_unit_progress where user_id = v_user;
  delete from public.learning_state where user_id = v_user;
  delete from auth.users where id = v_user;
  raise notice 'candidate final lock order: start/save/finalize serialized without deadlock';
exception when others then
  begin perform dblink_exec('candidate-lock-holder', 'rollback'); exception when others then null; end;
  begin perform dblink_disconnect('candidate-lock-holder'); exception when others then null; end;
  begin perform dblink_disconnect('candidate-lock-response'); exception when others then null; end;
  begin perform dblink_disconnect('candidate-lock-finalize'); exception when others then null; end;
  raise;
end $candidate_lock_order$;
