export function verifyBeforeCleanup(psql: (sql: string) => void, userId: string, sessionId: string) {
  const escaped = userId.replaceAll("'", "''");
  psql(`
do $$
begin
  if to_regprocedure('public.audit_fundamentals_progress_shadow_all(uuid,bigint)') is null then
    raise exception 'audit function is missing before cleanup';
  end if;
  if not exists (select 1 from public.fundamentals_progress_current_candidate
    where user_id = '${escaped}'::uuid and unit_id = 'fundamentals.cloud-concepts') then
    raise exception 'seed current progress is missing before cleanup';
  end if;
  if not exists (select 1 from public.fundamentals_final_sessions
    where user_id = '${escaped}'::uuid and session_id = '${sessionId}'::uuid) then
    raise exception 'seed final session is missing before cleanup';
  end if;
end $$;
`);
}

export function seedExistingProgress(psql: (sql: string) => void, userId: string, sessionId: string) {
  const escaped = userId.replaceAll("'", "''");
  psql(`
insert into public.learning_state(user_id, generation)
values ('${escaped}'::uuid, 0)
on conflict (user_id) do nothing;

insert into public.fundamentals_final_sessions(
  user_id, session_id, unit_id, content_version, catalog_hash, start_hash,
  question_order, responses, position, state, required_score
)
select '${escaped}'::uuid, '${sessionId}'::uuid, unit_id, content_version, content_hash,
       decode(repeat('ab', 32), 'hex'), '[]'::jsonb, '{}'::jsonb, 0, 'draft', 1
  from public.published_fundamentals_catalogs
 where unit_id = 'fundamentals.cloud-concepts'
 order by published_at desc
 limit 1;

insert into public.fundamentals_progress_current_candidate(
  user_id, unit_id, generation, revision, snapshot, source_watermarks
)
values (
  '${escaped}'::uuid,
  'fundamentals.cloud-concepts',
  0,
  7,
  jsonb_build_object('activeFinalSessionId', '${sessionId}', 'reached', jsonb_build_array('retained-step')),
  jsonb_build_object('events', 3)
)
on conflict (user_id, unit_id) do update set
  revision = excluded.revision,
  snapshot = excluded.snapshot,
  source_watermarks = excluded.source_watermarks;
`);
}
