-- Non-destructive cutover rehearsal.  No user identifiers are emitted.
create extension if not exists dblink;
insert into auth.users(id, email)
values ('78787878-7878-4787-8787-787878787878', 'cutover-guard@example.test');
insert into public.learning_state(user_id)
values ('78787878-7878-4787-8787-787878787878');
insert into public.published_fundamentals_catalogs(unit_id, content_version, content_hash, plan, final_questions)
values ('fundamentals.cutover-guard', 'guard-v1', extensions.digest('cutover-guard', 'sha256'),
  jsonb_build_array(
    jsonb_build_object('position',1,'kind','slide','id','guard-slide','required',true),
    jsonb_build_object('position',2,'kind','checkpoint','id','guard-check','required',true,
      'question',jsonb_build_object('questionId','guard-question','revision',1,'sourceVersion','guard-v1',
        'category','cutover','selectionPolarity','correct','requiredChoices',1,
        'explanationRef','guard-check-explanation',
        'choiceIds',jsonb_build_array('choice-a','choice-b'),'correctChoiceIds',jsonb_build_array('choice-a')))
  ), (select jsonb_agg(jsonb_build_object(
    'position', item - 1, 'questionId', 'guard-final-' || item, 'revision', 1,
    'sourceVersion', 'guard-v1', 'category', 'cutover', 'selectionPolarity', 'correct',
    'requiredChoices', 1, 'choiceIds', jsonb_build_array('choice-a','choice-b'),
    'correctChoiceIds', jsonb_build_array('choice-a')
  ) order by item) from generate_series(1,12) questions(item)));
insert into public.published_fundamentals_catalogs(unit_id, content_version, content_hash, plan, final_questions)
values ('fundamentals.cutover-guard', 'guard-v2', extensions.digest('cutover-guard-v2', 'sha256'),
  '[{"position":1,"kind":"slide","id":"guard-slide-v2","required":true}]'::jsonb,
  (select jsonb_agg(jsonb_build_object(
    'position', item - 1, 'questionId', 'guard-v2-final-' || item, 'revision', 1,
    'sourceVersion', 'guard-v2', 'category', 'cutover', 'selectionPolarity', 'correct',
    'requiredChoices', 1, 'choiceIds', jsonb_build_array('choice-a','choice-b'),
    'correctChoiceIds', jsonb_build_array('choice-a')
  ) order by item) from generate_series(1,12) questions(item)));
insert into public.published_fundamentals_catalogs(unit_id, content_version, content_hash, plan, final_questions)
values ('fundamentals.summary-unstarted', 'summary-v1', extensions.digest('summary-unstarted', 'sha256'),
  '[{"position":1,"kind":"slide","id":"summary-slide","required":true}]'::jsonb, '[]'::jsonb);
insert into public.fundamentals_unit_progress(
  user_id, unit_id, content_version, completed_slide_ids, furthest_plan_position, revision
) values (
  '78787878-7878-4787-8787-787878787878', 'fundamentals.cutover-guard', 'guard-v1',
  '["guard-slide"]', 1, 1
);
insert into auth.users(id, email)
values ('80808080-8080-4808-8080-808080808080', 'cutover-guard-events@example.test');
insert into public.learning_state(user_id)
values ('80808080-8080-4808-8080-808080808080');
insert into public.learning_events(
  user_id, event_id, payload_hash, schema_version, certification_id, question_id,
  question_revision, source_version, category, mode, answered_at, selected,
  correct, is_correct, duration_ms, attempt_number, prior_incorrect_count,
  review_correct, reward, fundamentals_session_id, learning_context,
  selection_polarity, required_choices
) values (
  '80808080-8080-4808-8080-808080808080',
  '88888888-8888-4888-8888-888888888888',
  extensions.digest('cutover-event', 'sha256'), 1, 'fundamentals',
  'cutover-question', 1, 'guard-v1', 'cutover', 'study', clock_timestamp(),
  '["choice-a"]'::jsonb, '["choice-a"]'::jsonb, true, 1000, 1, 0, null, 1,
  null,
  '{"kind":"lesson-checkpoint","unitId":"fundamentals.cutover-guard","contentVersion":"guard-v1","stepId":"guard-slide","position":1}'::jsonb,
  'correct', 1
);
insert into public.fundamentals_final_sessions(
  user_id, session_id, unit_id, content_version, catalog_hash, start_hash,
  question_order, responses, position, state, score, required_score, passed,
  submitted_at, submitted_received_at, submission_hash, revision
) values (
  '78787878-7878-4787-8787-787878787878', '77777777-7777-4777-8777-777777777777',
  'fundamentals.cutover-guard', 'guard-v1', extensions.digest('cutover-guard', 'sha256'),
  extensions.digest('cutover-guard-start', 'sha256'), '[]'::jsonb, '{}'::jsonb, 0, 'submitted', 0,
  10, false, clock_timestamp(), clock_timestamp(), extensions.digest('cutover-guard-submission', 'sha256'), 1
);
insert into public.fundamentals_final_sessions(
  user_id, session_id, unit_id, content_version, catalog_hash, start_hash,
  question_order, responses, position, state, score, required_score, passed,
  submitted_at, submitted_received_at, submission_hash, revision
) values (
  '78787878-7878-4787-8787-787878787878', '66666666-6666-4666-8666-666666666666',
  'fundamentals.cutover-guard', 'guard-v1', extensions.digest('cutover-guard', 'sha256'),
  extensions.digest('cutover-guard-passed-start', 'sha256'), '[]'::jsonb, '{}'::jsonb, 0,
  'submitted', 12, 10, true, clock_timestamp() - interval '1 hour',
  clock_timestamp() - interval '1 hour', extensions.digest('cutover-guard-passed', 'sha256'), 1
);
update public.fundamentals_unit_progress
   set passed_final_session_id = '66666666-6666-4666-8666-666666666666',
       passed_at = (select submitted_at from public.fundamentals_final_sessions
                     where session_id = '66666666-6666-4666-8666-666666666666')
 where user_id = '78787878-7878-4787-8787-787878787878'
   and unit_id = 'fundamentals.cutover-guard'
   and content_version = 'guard-v1';
insert into auth.users(id, email)
values ('79797979-7979-4797-8797-797979797979', 'cutover-guard-second@example.test');
insert into public.learning_state(user_id)
values ('79797979-7979-4797-8797-797979797979');
update public.learning_state set generation = 1
 where user_id = '79797979-7979-4797-8797-797979797979';
insert into public.fundamentals_unit_progress(
  user_id, unit_id, content_version, completed_slide_ids, furthest_plan_position, revision
) values (
  '79797979-7979-4797-8797-797979797979', 'fundamentals.cutover-guard', 'guard-v1',
  '["guard-slide"]', 1, 1
);
-- Simulate a missed shadow row: the guard must reject retirement until the
-- explicit all-source backfill has repaired it.
delete from public.fundamentals_progress_current_candidate
 where user_id = '78787878-7878-4787-8787-787878787878'
   and unit_id = 'fundamentals.cutover-guard';
delete from public.fundamentals_progress_current_candidate
 where user_id = '79797979-7979-4797-8797-797979797979'
   and unit_id = 'fundamentals.cutover-guard';

set role service_role;
select set_config('request.jwt.claim.role', 'service_role', false);
