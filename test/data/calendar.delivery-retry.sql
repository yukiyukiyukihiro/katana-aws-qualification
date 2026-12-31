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
