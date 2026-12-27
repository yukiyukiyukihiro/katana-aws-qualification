        select 1 from kaq_private.calendar_delivery_reservations
        where id = v_unknown_delivery and connection_subject_hash = repeat('a', 43) and state = 'existing'
      ) and exists (
        select 1 from kaq_private.calendar_delivery_reservations
        where id = v_changed_unknown_delivery and connection_subject_hash = repeat('a', 43) and state = 'unknown'
      ) and exists (
        select 1 from kaq_private.calendar_delivery_reservations
        where id in (v_reconnected_existing_delivery, v_reconnected_unknown_delivery)
          and connection_subject_hash = repeat('d', 43) and state = 'reserved'
      ));
  begin
    perform public.calendar_resolve_unknown_delivery(
      v_user_a, v_session_a, v_changed_unknown_delivery, v_changed_unknown_revision, 2,
      'google-event-changed-subject-lesson-1', 'google-event-changed-subject-found-1'
    );
  exception when sqlstate 'PT412' then v_failed := true;
  end;
  perform pg_temp.require_calendar_contract('different-subject reconnection rejects the previous connection revision', v_failed);
  v_failed := false;
  begin
    perform public.calendar_resolve_unknown_delivery(
      v_user_a, v_session_a, v_changed_unknown_delivery, v_changed_unknown_revision, 3,
      'google-event-changed-subject-lesson-1', 'google-event-changed-subject-found-1'
    );
  exception when sqlstate 'PT409' then v_failed := true;
  end;
  perform pg_temp.require_calendar_contract('different-subject reconnection rejects unknown recovery at the new revision',
    v_changed_subject_connection = v_connection_a and v_failed);
  v_failed := false;
  begin
    perform public.calendar_disconnect(v_user_a, v_session_a, v_connection_a, 2);
  exception when sqlstate 'PT412' then v_failed := true;
  end;
  perform pg_temp.require_calendar_contract('old connection revision cannot disconnect a different-subject reconnection', v_failed);
  v_failed := false;
  perform public.calendar_disconnect(v_user_a, v_session_a, v_connection_a, 3);
  insert into kaq_private.calendar_authorization_states(
    user_id, provider, locale, initiating_session_id, connection_revision_at_start,
    state_hash, pkce_verifier_sealed, nonce_sealed, expires_at
  ) values (
    v_user_a, 'outlook', 'ja', v_session_a, 0, repeat('s', 43),
    'v1.abcdefghijklmnop.' || repeat('p', 22),
    'v1.abcdefghijklmnop.' || repeat('n', 22), clock_timestamp() + interval '5 minutes'
  );
  insert into kaq_private.calendar_delivery_reservations(
    user_id, connection_id, external_calendar_id, certification_id, activity_id, learning_plan_revision,
    source_key_hash, provider_request_key, credential_revision, connection_subject_hash
  ) values (
    v_user_a, v_connection_a, 'calendar-a', 'clf-c02', 'lesson-1', 3,
    repeat('c', 43), 'google-event-lesson-1', 1, repeat('a', 43)
  ) returning id into v_delivery;
  update kaq_private.calendar_delivery_reservations set provider_event_id = 'event-1', state = 'created', completed_at = clock_timestamp()
    where id = v_delivery;
  begin
    update kaq_private.calendar_delivery_reservations set provider_event_id = 'event-2' where id = v_delivery;
  exception when sqlstate '23505' then v_failed := true;
  end;
  perform pg_temp.require_calendar_contract('provider event id cannot be overwritten', v_failed);

  insert into kaq_private.calendar_connections(user_id, provider, external_subject_hash, refresh_token_sealed)
    values (v_user_b, 'google', repeat('a', 43), 'v1.abcdefghijklmnop.' || repeat('d', 22))
    returning id into v_connection_b;
  perform pg_temp.require_calendar_contract('external identity may be separately consented by another user', exists (
    select 1 from kaq_private.calendar_connections
    where user_id = v_user_b and provider = 'google' and external_subject_hash = repeat('a', 43)
  ));
  begin
    perform public.calendar_forget_connection(v_user_b, v_session_b, v_connection_b, 0);
  exception when sqlstate 'PT409' then v_failed := true;
  end;
  perform pg_temp.require_calendar_contract('active calendar connection cannot be forgotten', v_failed);
  v_failed := false;
  v_rotated_credential_revision := public.calendar_rotate_refresh_token(
    v_user_b, v_session_b, v_connection_b, 1, 'v1.abcdefghijklmnop.' || repeat('y', 22)
  );
  perform public.calendar_disconnect(v_user_b, v_session_b, v_connection_b, 0);
  perform pg_temp.require_calendar_contract('ordinary rotation leaves the original connection revision valid for disconnect',
    v_rotated_credential_revision = 2 and exists (
      select 1 from kaq_private.calendar_connections
      where id = v_connection_b and status = 'disconnected' and revision = 1 and credential_revision = 3
    ));
  insert into kaq_private.calendar_authorization_states(
    user_id, provider, locale, initiating_session_id, connection_revision_at_start,
    state, issued_at, expires_at, completed_at, connection_id
  ) values (
    v_user_b, 'google', 'ja', v_session_b, 0, 'completed',
    clock_timestamp() - interval '1 minute', clock_timestamp() + interval '5 minutes',
    clock_timestamp(), v_connection_b
  );
  delete from auth.users where id = v_user_b;
  perform pg_temp.require_calendar_contract('account deletion cascades completed calendar authorization', not exists (
    select 1 from kaq_private.calendar_authorization_states where user_id = v_user_b
  ));
  perform pg_temp.require_calendar_contract('account deletion cascades its calendar connection', not exists (
    select 1 from kaq_private.calendar_connections where user_id = v_user_b
  ));

  update auth.sessions set not_after = null where id = v_session_a;
  v_same_subject_authorization := public.calendar_begin_authorization(
    v_user_a, 'google', 'ja', v_session_a, repeat('j', 43),
    'v1.abcdefghijklmnop.' || repeat('r', 22),
    'v1.abcdefghijklmnop.' || repeat('s', 22), clock_timestamp() + interval '5 minutes'
  );
  select authorization_id into v_same_subject_consumed from public.calendar_consume_authorization(
    'google', repeat('j', 43), v_user_a, v_session_a
  );
  v_same_subject_connection := public.calendar_complete_authorization(
    v_same_subject_consumed, v_user_a, v_session_a, repeat('a', 43),
    'v1.abcdefghijklmnop.' || repeat('t', 22)
  );
  update public.learning_plans set revision = 2 where user_id = v_user_a and certification_id = 'clf-c02';
  select delivery_id, delivery_state, retry_not_before
    into v_reconnected_existing_delivery, v_active_returned_state, v_reserved_retry_not_before
    from public.calendar_reserve_delivery(
      v_user_a, v_session_a, v_same_subject_connection, 5, 'calendar-a', 'clf-c02', 'lesson-1', 2,
      repeat('m', 43), 'google-event-active-submitting-lesson-1'
    );
  perform pg_temp.require_calendar_contract('same-account reconnect restores only unsent delivery with its retry deadline',
    v_reconnected_existing_delivery = v_active_delivery and v_active_returned_state = 'retryable'
      and v_reserved_retry_not_before > clock_timestamp()
      and (select learning_plan_revision = 2 from kaq_private.calendar_delivery_reservations
        where id = v_active_delivery));
  perform public.calendar_disconnect(v_user_a, v_session_a, v_connection_a, 5);
  perform public.calendar_forget_connection(v_user_a, v_session_a, v_connection_a, 6);
  perform pg_temp.require_calendar_contract('forget removes only the disconnected owner connection and cascaded local reservations',
    not exists (select 1 from kaq_private.calendar_connections where id = v_connection_a)
      and not exists (select 1 from kaq_private.calendar_delivery_reservations where connection_id = v_connection_a)
      and not exists (
        select 1 from kaq_private.calendar_authorization_states
        where user_id = v_user_a and provider = 'google'
      ));
  begin
    perform public.calendar_resolve_unknown_delivery(
      v_user_a, v_session_a, v_changed_unknown_delivery, v_changed_unknown_revision, 4,
      'google-event-changed-subject-lesson-1', 'google-event-changed-subject-found-1'
    );
  exception when sqlstate 'PT412' then v_failed := true;
  end;
  perform pg_temp.require_calendar_contract('deleted connection and cascaded delivery reject unknown recovery', v_failed);
  v_failed := false;

  delete from auth.users where id = v_user_a;
  perform pg_temp.require_calendar_contract('user deletion cascades credentials', not exists (
    select 1 from kaq_private.calendar_connections where user_id = v_user_a
  ));
  perform pg_temp.require_calendar_contract('user deletion cascades authorization state', not exists (
    select 1 from kaq_private.calendar_authorization_states where user_id = v_user_a
  ));
  perform pg_temp.require_calendar_contract('user deletion cascades delivery reservations', not exists (
    select 1 from kaq_private.calendar_delivery_reservations where user_id = v_user_a
  ));
end
$contract$;

rollback;
