begin;

create extension if not exists dblink;

do $test$
begin
  if has_function_privilege('anon', 'public.resolve_fundamentals_final_draft(text,bigint)', 'EXECUTE')
    or not has_function_privilege('authenticated', 'public.resolve_fundamentals_final_draft(text,bigint)', 'EXECUTE') then
    raise exception 'fundamentals resume resolver privilege boundary is invalid';
  end if;
end $test$;

insert into auth.users (id, email) values
  ('88888888-8888-4888-8888-888888888888', 'fundamentals-resume-a@example.test'),
  ('99999999-9999-4999-8999-999999999999', 'fundamentals-resume-b@example.test'),
  ('7e777777-7777-4777-8777-777777777777', 'fundamentals-resume-race@example.test');

insert into public.published_fundamentals_catalogs(
  unit_id, content_version, content_hash, plan, final_questions
)
values (
  'fundamentals.resume-test',
  repeat('a', 64),
  extensions.digest('fundamentals-resume-a', 'sha256'),
  jsonb_build_array(jsonb_build_object(
    'position', 1, 'kind', 'slide', 'id', 'resume-slide-1', 'required', true
  )),
  (
    select jsonb_agg(jsonb_build_object(
      'position', n - 1,
      'questionId', case when n = 1 then 'resume-final-1' else 'resume-final-' || n::text end,
      'revision', 1,
      'sourceVersion', repeat('a', 64),
      'category', 'resume',
      'selectionPolarity', 'correct',
      'requiredChoices', 1,
      'choiceIds', jsonb_build_array('a', 'b'),
      'correctChoiceIds', jsonb_build_array('a')
    ) order by n)
    from generate_series(1, 12) as question(n)
  )
);

insert into public.published_fundamentals_catalogs(
  unit_id, content_version, content_hash, plan, final_questions
)
select unit_id, repeat('b', 64), extensions.digest('fundamentals-resume-b', 'sha256'), plan, final_questions
from public.published_fundamentals_catalogs
where unit_id = 'fundamentals.resume-test' and content_version = repeat('a', 64);

insert into public.published_fundamentals_catalogs(
  unit_id, content_version, content_hash, plan, final_questions
)
select 'fundamentals.Resume_TEST', content_version, extensions.digest('fundamentals-resume-compatible-id', 'sha256'), plan, final_questions
from public.published_fundamentals_catalogs
where unit_id = 'fundamentals.resume-test' and content_version = repeat('a', 64);

insert into public.published_fundamentals_catalogs(
  unit_id, content_version, content_hash, plan, final_questions
)
select 'fundamentals.resume-orphan', content_version, extensions.digest('fundamentals-resume-orphan', 'sha256'), plan, final_questions
from public.published_fundamentals_catalogs
where unit_id = 'fundamentals.resume-test' and content_version = repeat('a', 64);

insert into public.published_fundamentals_catalogs(
  unit_id, content_version, content_hash, plan, final_questions
)
select 'fundamentals.resume-race', content_version, extensions.digest('fundamentals-resume-race', 'sha256'), plan, final_questions
from public.published_fundamentals_catalogs
where unit_id = 'fundamentals.resume-test' and content_version = repeat('a', 64);

set local role authenticated;
