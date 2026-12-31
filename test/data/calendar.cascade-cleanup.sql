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
