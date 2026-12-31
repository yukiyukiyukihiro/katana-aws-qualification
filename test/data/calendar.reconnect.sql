  perform pg_temp.require_calendar_contract('disconnect changes in-flight submission to unknown without changing its stable key', exists (
    select 1 from kaq_private.calendar_delivery_reservations
    where id = v_disconnect_delivery and state = 'unknown'
      and delivery_revision = v_disconnect_claim_revision + 1
      and provider_request_key = 'google-event-disconnect-submitting-lesson-1'
  ));
  begin
    perform public.calendar_record_delivery_result(
      v_user_a, v_session_a, v_disconnect_delivery, v_disconnect_claim_revision,
      'created', 'google-event-after-disconnect-1', null, null
    );
  exception when sqlstate 'PT412' then v_failed := true;
  end;
  perform pg_temp.require_calendar_contract('disconnect rejects delayed delivery completion', v_failed);
  v_failed := false;
  begin
    perform public.calendar_resolve_unknown_delivery(
      v_user_a, v_session_a, v_stale_delivery, v_stale_returned_revision, 1,
      'google-event-stale-submitting-lesson-1', 'google-event-stale-found-1'
    );
  exception when sqlstate 'PT412' then v_failed := true;
  end;
  perform pg_temp.require_calendar_contract('disconnect rejects unknown recovery from the previous connection revision', v_failed);
  v_failed := false;
  begin
    perform public.calendar_resolve_unknown_delivery(
      v_user_a, v_session_a, v_stale_delivery, v_stale_returned_revision, 2,
      'google-event-stale-submitting-lesson-1', 'google-event-stale-found-1'
    );
  exception when sqlstate 'PT409' then v_failed := true;
  end;
  perform pg_temp.require_calendar_contract('disconnected connection blocks current-generation unknown resolution', v_failed);
  v_failed := false;
  select connection_id, status, revision into v_link_connection, v_link_status, v_link_revision
    from public.calendar_read_link(v_user_a, v_session_a, 'google');
  perform pg_temp.require_calendar_contract('calendar link read exposes the disconnected owner link without credentials',
    v_link_connection = v_connection_a and v_link_status = 'disconnected' and v_link_revision = 2);
  update auth.sessions set not_after = clock_timestamp() - interval '1 second' where id = v_session_a;
  begin
    perform public.calendar_resolve_unknown_delivery(
      v_user_a, v_session_a, v_stale_delivery, v_stale_returned_revision, 2,
      'google-event-stale-submitting-lesson-1', 'google-event-stale-found-1'
    );
  exception when insufficient_privilege then v_failed := true;
  end;
  perform pg_temp.require_calendar_contract('expired session blocks read-only unknown resolution', v_failed);
  v_failed := false;
  update auth.sessions set not_after = null where id = v_session_a;
  v_changed_subject_authorization := public.calendar_begin_authorization(
    v_user_a, 'google', 'ja', v_session_a, repeat('i', 43),
    'v1.abcdefghijklmnop.' || repeat('u', 22),
    'v1.abcdefghijklmnop.' || repeat('v', 22), clock_timestamp() + interval '5 minutes'
  );
  select authorization_id into v_changed_subject_consumed from public.calendar_consume_authorization(
    'google', repeat('i', 43), v_user_a, v_session_a
  );
  v_changed_subject_connection := public.calendar_complete_authorization(
    v_changed_subject_consumed, v_user_a, v_session_a, repeat('d', 43),
    'v1.abcdefghijklmnop.' || repeat('w', 22)
  );
  begin
    perform public.calendar_reserve_delivery(
      v_user_a, v_session_a, v_connection_a, 2, 'calendar-a', 'clf-c02', 'lesson-1', 1,
      repeat('u', 43), 'google-event-unknown-lesson-1'
    );
  exception when sqlstate 'PT412' then v_failed := true;
  end;
  perform pg_temp.require_calendar_contract('stale connection revision cannot reserve a reconnected subject delivery', v_failed);
  v_failed := false;
  select delivery_id into v_reconnected_existing_delivery from public.calendar_reserve_delivery(
    v_user_a, v_session_a, v_connection_a, 3, 'calendar-a', 'clf-c02', 'lesson-1', 1,
    repeat('u', 43), 'google-event-unknown-lesson-1'
  );
  select delivery_id into v_reconnected_unknown_delivery from public.calendar_reserve_delivery(
    v_user_a, v_session_a, v_connection_a, 3, 'calendar-a', 'clf-c02', 'lesson-1', 1,
    repeat('o', 43), 'google-event-changed-subject-lesson-1'
  );
  select external_subject_hash into v_read_subject_hash
    from public.calendar_read_connection(v_user_a, v_session_a, 'google');
  perform pg_temp.require_calendar_contract('reconnected subject has separate reservations for prior created and unknown history',
    v_read_subject_hash = repeat('d', 43)
      and v_reconnected_existing_delivery <> v_unknown_delivery
      and v_reconnected_unknown_delivery <> v_changed_unknown_delivery
      and (select count(*) = 2 from kaq_private.calendar_delivery_reservations
        where connection_id = v_connection_a and source_key_hash = repeat('u', 43))
      and (select count(*) = 2 from kaq_private.calendar_delivery_reservations
        where connection_id = v_connection_a and source_key_hash = repeat('o', 43))
      and exists (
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
