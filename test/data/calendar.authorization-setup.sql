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
