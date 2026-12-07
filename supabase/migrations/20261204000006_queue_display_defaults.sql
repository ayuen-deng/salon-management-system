-- Public queue display settings are managed in Phase 3. Seed safe defaults now
-- so the Phase 2 board uses persisted copy and has voice disabled by default.
insert into public.app_setting (location_id, key, value)
select id, 'queue_display_settings', jsonb_build_object(
  'instruction_text', 'Please pay at reception, then watch this screen for your turn.',
  'show_clock', true,
  'show_counters', true,
  'voice_enabled', false,
  'repeat_count', 1,
  'repeat_interval_seconds', 2,
  'volume', 0.8,
  'phrase_template', 'Ticket {code}, please proceed to {destination}.'
)
from public.location
on conflict (location_id, key) do nothing;
