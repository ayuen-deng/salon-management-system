-- Queue-screen pairing codes are one-use. Lock the device row while consuming
-- the code so simultaneous pairing requests cannot create extra sessions.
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
  limit 1
  for update;

  if v_device_id is null then
    return jsonb_build_object('success', false, 'code', 'INVALID_PAIRING', 'message', 'This pairing code is invalid or the queue screen has been revoked. Ask a manager for a current code.');
  end if;

  insert into public.kiosk_device_session (device_id, session_hash)
  values (v_device_id, p_session_hash);
  update public.device set pairing_code = null where id = v_device_id;

  return jsonb_build_object('success', true);
end;
$$;

revoke all on function public.register_queue_display_session(text, text) from public, anon, authenticated;
grant execute on function public.register_queue_display_session(text, text) to service_role;
