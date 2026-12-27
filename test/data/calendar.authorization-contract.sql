    user_id, certification_id, status, start_on, deadline, weekly_minutes, free_weekdays, days_off, payload_hash
  ) values (
    v_user_a, 'clf-c02', 'active', date '2027-01-01', null, 240,
    array[0, 1, 2]::smallint[], array[]::date[], decode(repeat('a', 64), 'hex')
  );
  insert into public.learning_plan_items(
    user_id, certification_id, position, activity_id, kind, planned_on, minutes
  ) values (v_user_a, 'clf-c02', 0, 'lesson-1', 'lesson', date '2027-01-01', 30);
  select activity_id, kind, planned_on, minutes
    into v_plan_activity_id, v_plan_kind, v_plan_date, v_plan_minutes
    from public.calendar_read_plan_items(v_user_a, v_session_a, 'clf-c02', 0);
  perform pg_temp.require_calendar_contract('active calendar plan read returns ordered persisted item',
    v_plan_activity_id = 'lesson-1' and v_plan_kind = 'lesson'
      and v_plan_date = date '2027-01-01' and v_plan_minutes = 30);
  perform pg_temp.require_calendar_contract('calendar plan read returns no row for stale revision', not exists (
    select 1 from public.calendar_read_plan_items(v_user_a, v_session_a, 'clf-c02', 1)
  ));
  foreach v_requested_locale in array array['en', 'ja', 'zh-CN', 'zh-TW', 'ko', 'pt', 'fr', 'de', 'es', 'it'] loop
    v_locale_ordinal := v_locale_ordinal + 1;
    v_state_hash := lpad(v_locale_ordinal::text, 43, 'a');
    v_authorization := public.calendar_begin_authorization(
      v_user_a, 'google', v_requested_locale, v_session_a, v_state_hash,
      'v1.abcdefghijklmnop.' || repeat('v', 22),
      'v1.abcdefghijklmnop.' || repeat('w', 22), clock_timestamp() + interval '5 minutes'
    );
    select authorization_id, locale into v_consumed_authorization, v_consumed_locale
      from public.calendar_consume_authorization('google', v_state_hash, v_user_a, v_session_a);
    perform pg_temp.require_calendar_contract('authorization consume returns the accepted locale',
      v_consumed_authorization = v_authorization and v_consumed_locale = v_requested_locale);
    begin
      perform public.calendar_consume_authorization('google', v_state_hash, v_user_a, v_session_a);
    exception when insufficient_privilege then v_failed := true;
    end;
    perform pg_temp.require_calendar_contract('authorization state can be consumed only once', v_failed);
    v_failed := false;
    perform public.calendar_fail_authorization(v_authorization, v_user_a, v_session_a, 'consent_denied');
    perform pg_temp.require_calendar_contract('terminal authorization failure clears the active state', exists (
      select 1 from kaq_private.calendar_authorization_states
      where id = v_authorization and state = 'failed' and state_hash is null
        and pkce_verifier_sealed is null and nonce_sealed is null and failure_code = 'consent_denied'
    ));
  end loop;
  begin
    perform public.calendar_begin_authorization(
      v_user_a, 'google', 'unknown', v_session_a, repeat('z', 43),
      'v1.abcdefghijklmnop.' || repeat('v', 22),
      'v1.abcdefghijklmnop.' || repeat('w', 22), clock_timestamp() + interval '5 minutes'
    );
  exception when invalid_parameter_value then v_failed := true;
  end;
  perform pg_temp.require_calendar_contract('unknown authorization locale is rejected', v_failed);
  v_failed := false;
  insert into kaq_private.calendar_authorization_states(
    user_id, provider, locale, initiating_session_id, connection_revision_at_start,
    state_hash, pkce_verifier_sealed, nonce_sealed, issued_at, expires_at
  ) values (
    v_user_a, 'outlook', 'ja', v_session_a, 0, repeat('e', 43),
    'v1.abcdefghijklmnop.' || repeat('v', 22),
    'v1.abcdefghijklmnop.' || repeat('w', 22),
    clock_timestamp() - interval '2 minutes', clock_timestamp() - interval '1 minute'
  ) returning id into v_expired_authorization;
  call public.calendar_expire_authorizations(1);
  perform pg_temp.require_calendar_contract('bounded expiry procedure clears abandoned sealed OAuth material', exists (
    select 1 from kaq_private.calendar_authorization_states
    where id = v_expired_authorization and state = 'expired' and state_hash is null
      and pkce_verifier_sealed is null and nonce_sealed is null
  ));
  insert into kaq_private.calendar_connections(user_id, provider, external_subject_hash, refresh_token_sealed)
    values (v_user_a, 'google', repeat('a', 43), 'v1.abcdefghijklmnop.' || repeat('b', 22))
    returning id into v_connection_a;
  select connection_id, provider, external_subject_hash, refresh_token_sealed, credential_revision, revision
    into v_read_connection, v_read_provider, v_read_subject_hash, v_read_token, v_read_credential_revision, v_read_revision
    from public.calendar_read_connection(v_user_a, v_session_a, 'google');
  perform pg_temp.require_calendar_contract('active calendar read returns the current user connection',
    v_read_connection = v_connection_a and v_read_provider = 'google' and v_read_subject_hash = repeat('a', 43)
      and v_read_token = 'v1.abcdefghijklmnop.' || repeat('b', 22)
      and v_read_credential_revision = 1 and v_read_revision = 0);
  perform pg_temp.require_calendar_contract('active calendar read returns no row for another provider', not exists (
    select 1 from public.calendar_read_connection(v_user_a, v_session_a, 'outlook')
  ));
  select connection_id, status, revision into v_link_connection, v_link_status, v_link_revision
    from public.calendar_read_link(v_user_a, v_session_a, 'google');
  perform pg_temp.require_calendar_contract('calendar link read returns active owner link without credentials',
    v_link_connection = v_connection_a and v_link_status = 'active' and v_link_revision = 0);
  begin
    perform public.calendar_read_connection(v_user_a, gen_random_uuid(), 'google');
  exception when insufficient_privilege then v_failed := true;
  end;
  perform pg_temp.require_calendar_contract('active calendar read rejects another session', v_failed);
  v_failed := false;
  select delivery_id into v_reserved_delivery from public.calendar_reserve_delivery(
    v_user_a, v_session_a, v_connection_a, 0, 'calendar-a', 'clf-c02', 'lesson-1', 0,
    repeat('r', 43), 'google-event-reserved-lesson-1'
  );
  perform pg_temp.require_calendar_contract('calendar reserve accepts only the persisted plan activity',
    v_reserved_delivery is not null);
  select delivery_revision, retry_not_before into v_claim_revision, v_claim_retry_not_before
    from public.calendar_claim_delivery(v_user_a, v_session_a, v_reserved_delivery, 0);
  perform pg_temp.require_calendar_contract('claim returns retry-not-before field for a due reservation',
    v_claim_retry_not_before is null);
  v_retry_revision := public.calendar_record_delivery_result(
    v_user_a, v_session_a, v_reserved_delivery, v_claim_revision, 'retryable', null, 'throttled', 90000
  );
  select retry_not_before into v_retry_not_before from kaq_private.calendar_delivery_reservations
    where id = v_reserved_delivery;
  perform pg_temp.require_calendar_contract('retryable delivery persists sanitized retry-after',
    v_retry_not_before is not null and v_retry_not_before > clock_timestamp() + interval '24 hours');
  select retry_not_before into v_reserved_retry_not_before from public.calendar_reserve_delivery(
    v_user_a, v_session_a, v_connection_a, 0, 'calendar-a', 'clf-c02', 'lesson-1', 0,
    repeat('r', 43), 'google-event-reserved-lesson-1'
  );
  perform pg_temp.require_calendar_contract('reserve returns the persisted retry-not-before',
    v_reserved_retry_not_before = v_retry_not_before);
  begin
    perform public.calendar_claim_delivery(v_user_a, v_session_a, v_reserved_delivery, v_retry_revision);
  exception when sqlstate 'PT429' then v_failed := true;
  end;
  perform pg_temp.require_calendar_contract('retryable delivery cannot be claimed before retry-after', v_failed);
  v_failed := false;
  select delivery_id into v_rebind_reserved_delivery from public.calendar_reserve_delivery(
    v_user_a, v_session_a, v_connection_a, 0, 'calendar-a', 'clf-c02', 'lesson-1', 0,
    repeat('b', 43), 'google-event-rebind-reserved-lesson-1'
  );
  select reserved_at into v_rebind_reserved_at from kaq_private.calendar_delivery_reservations
    where id = v_rebind_reserved_delivery;

  select delivery_id into v_unknown_delivery from public.calendar_reserve_delivery(
    v_user_a, v_session_a, v_connection_a, 0, 'calendar-a', 'clf-c02', 'lesson-1', 0,
    repeat('u', 43), 'google-event-unknown-lesson-1'
  );
  select delivery_revision into v_unknown_claim_revision
    from public.calendar_claim_delivery(v_user_a, v_session_a, v_unknown_delivery, 0);
  v_unknown_revision := public.calendar_record_delivery_result(
    v_user_a, v_session_a, v_unknown_delivery, v_unknown_claim_revision, 'unknown', null, 'response_lost', null
  );
  update public.learning_plans set revision = 1 where user_id = v_user_a and certification_id = 'clf-c02';
  select delivery_revision, retry_not_before
    into v_rebind_retry_returned_revision, v_rebind_retry_returned_not_before
    from public.calendar_reserve_delivery(
      v_user_a, v_session_a, v_connection_a, 0, 'calendar-a', 'clf-c02', 'lesson-1', 1,
      repeat('r', 43), 'google-event-reserved-lesson-1'
    );
  perform pg_temp.require_calendar_contract('retryable no-event delivery rebinds to the active plan without losing retry-after',
    v_rebind_retry_returned_revision = v_retry_revision + 1 and v_rebind_retry_returned_not_before = v_retry_not_before
      and exists (
        select 1 from kaq_private.calendar_delivery_reservations
        where id = v_reserved_delivery and state = 'retryable' and learning_plan_revision = 1
          and provider_request_key = 'google-event-reserved-lesson-1'
          and external_calendar_id = 'calendar-a' and source_key_hash = repeat('r', 43)
          and retry_not_before = v_retry_not_before and completed_at is null
      ));
  select delivery_revision into v_rebind_reserved_returned_revision
    from public.calendar_reserve_delivery(
      v_user_a, v_session_a, v_connection_a, 0, 'calendar-a', 'clf-c02', 'lesson-1', 1,
      repeat('b', 43), 'google-event-rebind-reserved-lesson-1'
    );
  perform pg_temp.require_calendar_contract('reserved no-event delivery rebinds and preserves its reservation timestamp',
    v_rebind_reserved_returned_revision = 1 and exists (
      select 1 from kaq_private.calendar_delivery_reservations
      where id = v_rebind_reserved_delivery and state = 'reserved' and learning_plan_revision = 1
        and provider_request_key = 'google-event-rebind-reserved-lesson-1'
        and external_calendar_id = 'calendar-a' and source_key_hash = repeat('b', 43)
        and retry_not_before is null and reserved_at = v_rebind_reserved_at and completed_at is null
    ));
  select delivery_id, delivery_state, provider_request_key
    into v_returned_delivery, v_returned_state, v_returned_request_key
    from public.calendar_reserve_delivery(
      v_user_a, v_session_a, v_connection_a, 0, 'calendar-a', 'clf-c02', 'lesson-1', 1,
      repeat('u', 43), 'google-event-unknown-lesson-1'
    );
  perform pg_temp.require_calendar_contract('resaving an immutable activity returns the persisted unknown delivery',
    v_returned_delivery = v_unknown_delivery and v_returned_state = 'unknown'
      and v_returned_request_key = 'google-event-unknown-lesson-1'
      and (select learning_plan_revision = 0 from kaq_private.calendar_delivery_reservations where id = v_unknown_delivery));
  select delivery_id into v_stale_delivery from public.calendar_reserve_delivery(
    v_user_a, v_session_a, v_connection_a, 0, 'calendar-a', 'clf-c02', 'lesson-1', 1,
    repeat('l', 43), 'google-event-stale-submitting-lesson-1'
  );
  select delivery_revision into v_stale_claim_revision
    from public.calendar_claim_delivery(v_user_a, v_session_a, v_stale_delivery, 0);
