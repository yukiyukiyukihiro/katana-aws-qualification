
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
