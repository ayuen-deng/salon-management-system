create extension if not exists pgtap with schema extensions;

begin;
select extensions.plan(5);

select extensions.ok(
  to_regprocedure('public.register_queue_display_session(text,text)') is not null
  and to_regprocedure('public.queue_display_session_valid(text)') is not null,
  'queue display pairing and verification RPCs exist'
);

select extensions.ok(
  has_function_privilege('service_role', 'public.register_queue_display_session(text,text)', 'execute')
  and has_function_privilege('service_role', 'public.queue_display_session_valid(text)', 'execute')
  and not has_function_privilege('anon', 'public.register_queue_display_session(text,text)', 'execute')
  and not has_function_privilege('authenticated', 'public.register_queue_display_session(text,text)', 'execute')
  and not has_function_privilege('anon', 'public.queue_display_session_valid(text)', 'execute')
  and not has_function_privilege('authenticated', 'public.queue_display_session_valid(text)', 'execute'),
  'pairing secrets can be used only by trusted server code'
);

select extensions.ok(
  (select relrowsecurity from pg_class where oid = 'public.kiosk_device_session'::regclass)
  and not has_table_privilege('anon', 'public.kiosk_device_session', 'select')
  and not has_table_privilege('authenticated', 'public.kiosk_device_session', 'select'),
  'paired device sessions remain protected by RLS and table grants'
);

select extensions.ok(
  position('queue_display_changed' in pg_get_functiondef('public.broadcast_salon_table_change()'::regprocedure)) > 0
  and position('salon:queue-display' in pg_get_functiondef('public.broadcast_salon_table_change()'::regprocedure)) > 0,
  'public queue refresh signals are data-free invalidations'
);

select extensions.ok(
  exists (
    select 1 from public.app_setting
    where key = 'queue_display_settings'
      and value->>'voice_enabled' = 'false'
      and value->>'instruction_text' is not null
  ),
  'queue display starts with persisted instructions and voice disabled'
);

select * from extensions.finish();
rollback;
