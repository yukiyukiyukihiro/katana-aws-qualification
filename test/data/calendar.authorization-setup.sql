-- DB の認可境界と登録結果の遷移を、外部サービスの応答に依存せず検査する。
begin;

create function pg_temp.require_calendar_contract(p_label text, p_value boolean)
returns void language plpgsql as $$
begin
  if p_value is distinct from true then raise exception 'calendar connection contract failed: %', p_label; end if;
end
$$;

select set_config('kaq.test.user_a', :'user_a', true);
select set_config('kaq.test.user_b', :'user_b', true);

do $contract$
declare
  v_table text;
  v_function regprocedure;
  v_user_a uuid := current_setting('kaq.test.user_a')::uuid;
  v_user_b uuid := current_setting('kaq.test.user_b')::uuid;
  v_session_a uuid;
  v_session_b uuid;
  v_authorization uuid;
  v_expired_authorization uuid;
  v_consumed_authorization uuid;
  v_consumed_locale text;
  v_requested_locale text;
  v_locale_ordinal integer := 0;
  v_state_hash text;
  v_connection_a uuid;
  v_connection_b uuid;
  v_delivery uuid;
  v_read_connection uuid;
  v_read_provider text;
  v_read_subject_hash text;
  v_read_token text;
  v_read_credential_revision bigint;
  v_read_revision bigint;
  v_link_connection uuid;
  v_link_status text;
  v_link_revision bigint;
  v_plan_activity_id text;
  v_plan_kind text;
  v_plan_date date;
  v_plan_minutes integer;
  v_reserved_delivery uuid;
  v_claim_revision bigint;
  v_claim_retry_not_before timestamptz;
  v_retry_revision bigint;
  v_retry_not_before timestamptz;
  v_reserved_retry_not_before timestamptz;
  v_rebind_reserved_delivery uuid;
  v_rebind_reserved_at timestamptz;
  v_rebind_reserved_returned_revision bigint;
  v_rebind_retry_returned_revision bigint;
  v_rebind_retry_returned_not_before timestamptz;
  v_unknown_delivery uuid;
  v_unknown_claim_revision bigint;
  v_unknown_revision bigint;
  v_returned_delivery uuid;
  v_returned_state text;
  v_returned_request_key text;
  v_resolved_revision bigint;
  v_stale_delivery uuid;
  v_stale_claim_revision bigint;
  v_stale_returned_revision bigint;
  v_stale_returned_state text;
  v_stale_lease_expires_at timestamptz;
  v_active_delivery uuid;
  v_active_claim_revision bigint;
  v_active_returned_revision bigint;
  v_active_returned_state text;
  v_active_lease_expires_at timestamptz;
  v_rotated_credential_revision bigint;
  v_active_final_revision bigint;
  v_same_subject_authorization uuid;
  v_same_subject_consumed uuid;
  v_same_subject_connection uuid;
  v_changed_unknown_delivery uuid;
  v_changed_unknown_claim_revision bigint;
  v_changed_unknown_revision bigint;
  v_changed_subject_authorization uuid;
  v_changed_subject_consumed uuid;
  v_changed_subject_connection uuid;
  v_reconnected_existing_delivery uuid;
  v_reconnected_unknown_delivery uuid;
  v_disconnect_delivery uuid;
  v_disconnect_claim_revision bigint;
  v_failed boolean := false;
begin
  foreach v_table in array array[
    'calendar_connections', 'calendar_authorization_states', 'calendar_delivery_reservations'
  ] loop
    perform pg_temp.require_calendar_contract(v_table || ' is private',
      to_regclass('kaq_private.' || v_table) is not null);
    perform pg_temp.require_calendar_contract(v_table || ' has RLS', (
      select relrowsecurity from pg_class where oid = to_regclass('kaq_private.' || v_table)
    ));
    perform pg_temp.require_calendar_contract(v_table || ' denies anonymous table access',
      not has_table_privilege('anon', 'kaq_private.' || v_table, 'select,insert,update,delete'));
    perform pg_temp.require_calendar_contract(v_table || ' denies browser table access',
      not has_table_privilege('authenticated', 'kaq_private.' || v_table, 'select,insert,update,delete'));
  end loop;

  foreach v_function in array array[
    'public.calendar_begin_authorization(uuid,text,text,uuid,text,text,text,timestamp with time zone)'::regprocedure,
    'public.calendar_consume_authorization(text,text,uuid,uuid)'::regprocedure,
    'public.calendar_fail_authorization(uuid,uuid,uuid,text)'::regprocedure,
    'public.calendar_complete_authorization(uuid,uuid,uuid,text,text)'::regprocedure,
    'public.calendar_disconnect(uuid,uuid,uuid,bigint)'::regprocedure,
    'public.calendar_forget_connection(uuid,uuid,uuid,bigint)'::regprocedure,
    'public.calendar_rotate_refresh_token(uuid,uuid,uuid,bigint,text)'::regprocedure,
    'public.calendar_read_connection(uuid,uuid,text)'::regprocedure,
    'public.calendar_read_link(uuid,uuid,text)'::regprocedure,
    'public.calendar_read_plan_items(uuid,uuid,text,bigint)'::regprocedure,
    'public.calendar_reserve_delivery(uuid,uuid,uuid,bigint,text,text,text,bigint,text,text)'::regprocedure,
    'public.calendar_claim_delivery(uuid,uuid,uuid,bigint)'::regprocedure,
    'public.calendar_record_delivery_result(uuid,uuid,uuid,bigint,text,text,text,integer)'::regprocedure,
    'public.calendar_resolve_unknown_delivery(uuid,uuid,uuid,bigint,bigint,text,text)'::regprocedure
  ] loop
    perform pg_temp.require_calendar_contract(v_function::text || ' denies anonymous execution',
      not has_function_privilege('anon', v_function, 'execute'));
    perform pg_temp.require_calendar_contract(v_function::text || ' denies browser execution',
      not has_function_privilege('authenticated', v_function, 'execute'));
    perform pg_temp.require_calendar_contract(v_function::text || ' grants only server execution',
      has_function_privilege('service_role', v_function, 'execute'));
  end loop;
  perform pg_temp.require_calendar_contract('authorization expiry procedure denies anonymous execution',
    not has_function_privilege('anon', 'public.calendar_expire_authorizations(integer)'::regprocedure, 'execute'));
  perform pg_temp.require_calendar_contract('authorization expiry procedure denies browser execution',
    not has_function_privilege('authenticated', 'public.calendar_expire_authorizations(integer)'::regprocedure, 'execute'));
  perform pg_temp.require_calendar_contract('authorization expiry procedure grants server execution',
    has_function_privilege('service_role', 'public.calendar_expire_authorizations(integer)'::regprocedure, 'execute'));

  perform pg_temp.require_calendar_contract('only sealed refresh-token column exists', not exists (
    select 1 from information_schema.columns
    where table_schema = 'kaq_private' and table_name = 'calendar_connections'
      and column_name in ('access_token', 'authorization_code', 'refresh_token')
  ));
  perform pg_temp.require_calendar_contract('authorization state keeps no plaintext PKCE or nonce column', not exists (
    select 1 from information_schema.columns
    where table_schema = 'kaq_private' and table_name = 'calendar_authorization_states'
      and column_name in ('pkce_verifier', 'nonce')
  ));
  perform pg_temp.require_calendar_contract('authorization state binds an auth session', exists (
    select 1 from pg_constraint where conrelid = 'kaq_private.calendar_authorization_states'::regclass
      and contype = 'f' and confrelid = 'auth.sessions'::regclass
  ));
  perform pg_temp.require_calendar_contract('authorization state has single-use hash index', exists (
    select 1 from pg_indexes where schemaname = 'kaq_private'
      and indexname = 'calendar_authorization_state_hash_idx'
      and indexdef like '%provider, state_hash%'
  ));
  perform pg_temp.require_calendar_contract('one authorization can be active for each user and provider', exists (
    select 1 from pg_indexes where schemaname = 'kaq_private'
      and indexname = 'calendar_authorization_one_active_idx'
      and indexdef like '%user_id, provider%'
  ));
  perform pg_temp.require_calendar_contract('all calendar records cascade from the auth user', (
    select count(*) = 2 from pg_constraint constraint_row
    join pg_attribute attribute on attribute.attrelid = constraint_row.conrelid
      and attribute.attnum = any(constraint_row.conkey)
    where constraint_row.contype = 'f' and constraint_row.confdeltype = 'c'
      and constraint_row.confrelid = 'auth.users'::regclass
      and attribute.attname = 'user_id'
      and constraint_row.conrelid in (
        'kaq_private.calendar_connections'::regclass,
        'kaq_private.calendar_authorization_states'::regclass
      )
  ) and exists (
    select 1 from pg_constraint
    where conrelid = 'kaq_private.calendar_delivery_reservations'::regclass
      and contype = 'f' and confdeltype = 'c'
      and confrelid = 'kaq_private.calendar_connections'::regclass
  ));

  select id into v_session_a from auth.sessions where user_id = v_user_a order by created_at desc limit 1;
  select id into v_session_b from auth.sessions where user_id = v_user_b order by created_at desc limit 1;
  perform pg_temp.require_calendar_contract('test user has an auth session', v_session_a is not null);
  perform pg_temp.require_calendar_contract('second test user has an auth session', v_session_b is not null);
  insert into public.learning_plans(
