-- Public display refreshes contain no visit data. The display performs its own
-- server-side read after receiving this invalidation event.
create or replace function public.broadcast_salon_table_change()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, realtime, public
as $$
begin
  perform realtime.send(
    jsonb_build_object('table', TG_TABLE_NAME),
    'salon_data_changed',
    'salon:changes',
    true
  );

  if TG_TABLE_NAME = 'business_day' then
    perform realtime.send(
      '{}'::jsonb,
      'business_day_status_changed',
      'salon:kiosk-day-status',
      false
    );
  end if;

  if TG_TABLE_NAME in ('visit', 'visit_service', 'app_user', 'service_variant', 'service') then
    perform realtime.send(
      '{}'::jsonb,
      'queue_display_changed',
      'salon:queue-display',
      false
    );
  end if;

  return null;
end;
$$;

revoke all on function public.broadcast_salon_table_change() from public, anon, authenticated;

create or replace function public.register_queue_display_session(
  p_pairing_code text,
  p_session_hash text
)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  v_device_id uuid;
begin
  if p_pairing_code !~ '^\d{6}$' or p_session_hash !~ '^[a-f0-9]{64}$' then
    return jsonb_build_object('success', false, 'code', 'INVALID_PAIRING', 'message', 'Enter the six-digit queue display pairing code.');
  end if;

  select id into v_device_id
  from public.device
  where pairing_code = p_pairing_code
    and kind = 'queue_screen'
    and revoked_at is null
  order by created_at desc
  limit 1;

  if v_device_id is null then
    return jsonb_build_object('success', false, 'code', 'INVALID_PAIRING', 'message', 'This pairing code is invalid or the queue screen has been revoked. Ask a manager for a current code.');
  end if;

  insert into public.kiosk_device_session (device_id, session_hash)
  values (v_device_id, p_session_hash);

  return jsonb_build_object('success', true);
end;
$$;

create or replace function public.queue_display_session_valid(p_session_hash text)
returns boolean
language sql
security definer
stable
set search_path = pg_catalog, public
as $$
  select exists (
    select 1
    from public.kiosk_device_session s
    join public.device d on d.id = s.device_id
    where s.session_hash = p_session_hash
      and s.expires_at > now()
      and d.kind = 'queue_screen'
      and d.revoked_at is null
  );
$$;

revoke all on function public.register_queue_display_session(text, text) from public, anon, authenticated;
revoke all on function public.queue_display_session_valid(text) from public, anon, authenticated;
grant execute on function public.register_queue_display_session(text, text) to service_role;
grant execute on function public.queue_display_session_valid(text) to service_role;
