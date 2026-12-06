-- Device revocation invalidates the queue screen's ability to announce. Signal
-- only a refresh marker; never expose device identity or visit data publicly.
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
    perform realtime.send('{}'::jsonb, 'business_day_status_changed', 'salon:kiosk-day-status', false);
  end if;

  if TG_TABLE_NAME in ('visit', 'visit_service', 'app_user', 'service_variant', 'service', 'device') then
    perform realtime.send('{}'::jsonb, 'queue_display_changed', 'salon:queue-display', false);
  end if;

  return null;
end;
$$;

revoke all on function public.broadcast_salon_table_change() from public, anon, authenticated;
