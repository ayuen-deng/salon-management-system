create extension if not exists pgtap with schema extensions;

begin;
select extensions.plan(14);

select extensions.ok(
  exists (select 1 from pg_enum e join pg_type t on t.oid = e.enumtypid where t.typname = 'service_line_status' and e.enumlabel = 'called'),
  'called is a valid service-line state'
);

select extensions.ok(
  (select is_nullable = 'YES' from information_schema.columns where table_schema='public' and table_name='visit' and column_name='ticket_code')
  and exists (select 1 from information_schema.columns where table_schema='public' and table_name='visit' and column_name='queue_seq')
  and exists (select 1 from information_schema.columns where table_schema='public' and table_name='visit' and column_name='original_queue_seq')
  and exists (select 1 from information_schema.columns where table_schema='public' and table_name='visit' and column_name='audience'),
  'unpaid drafts can remain unnumbered and visits store audience and FIFO positions'
);

select extensions.ok(
  exists (select 1 from pg_indexes where schemaname='public' and indexname='idx_visit_business_day_queue_seq'),
  'queue positions are unique within each business day'
);

select extensions.ok(
  exists (select 1 from information_schema.columns where table_schema='public' and table_name='visit_service' and column_name='called_at')
  and exists (select 1 from information_schema.columns where table_schema='public' and table_name='visit_service' and column_name='called_by')
  and exists (select 1 from information_schema.columns where table_schema='public' and table_name='visit_service' and column_name='call_count'),
  'call and recall metadata is persisted'
);

select extensions.ok(
  to_regprocedure('public.next_queue_seq(uuid)') is not null
  and to_regprocedure('public.call_service_line(uuid,uuid,text)') is not null
  and to_regprocedure('public.recall_service_line(uuid,uuid,text)') is not null
  and to_regprocedure('public.no_show_service_line(uuid,uuid,text)') is not null
  and to_regprocedure('public.start_queue_service_line(uuid,uuid,text)') is not null
  and to_regprocedure('public.restore_queue_position(uuid,uuid,text)') is not null,
  'FIFO, call, recall, no-show, start and restore RPCs exist'
);

select extensions.ok(
  has_function_privilege('service_role','public.call_service_line(uuid,uuid,text)','execute')
  and has_function_privilege('service_role','public.start_queue_service_line(uuid,uuid,text)','execute')
  and has_function_privilege('service_role','public.restore_queue_position(uuid,uuid,text)','execute')
  and not has_function_privilege('authenticated','public.call_service_line(uuid,uuid,text)','execute')
  and not has_function_privilege('authenticated','public.start_queue_service_line(uuid,uuid,text)','execute')
  and not has_function_privilege('authenticated','public.restore_queue_position(uuid,uuid,text)','execute'),
  'actor-ID queue RPCs are callable only by trusted server code'
);

select extensions.ok(
  has_function_privilege('service_role','public.next_ticket_code(uuid,text)','execute')
  and not has_function_privilege('authenticated','public.next_ticket_code(uuid,text)','execute'),
  'ticket codes cannot be allocated directly by browser roles'
);

select extensions.ok(
  exists (select 1 from pg_trigger where tgrelid='public.payment'::regclass and tgname='trg_assign_paid_visit_queue_seq' and not tgisinternal)
  and exists (select 1 from pg_trigger where tgrelid='public.visit'::regclass and tgname='trg_assign_paper_visit_queue_seq' and not tgisinternal),
  'confirmed payments and paid paper entries receive FIFO positions transactionally'
);

select extensions.ok(
  exists (select 1 from pg_trigger where tgrelid='public.visit'::regclass and tgname='trg_one_open_kiosk_order_per_phone' and not tgisinternal),
  'the database enforces one active kiosk order per normalized phone'
);

select extensions.ok(
  not has_function_privilege('anon','public.enforce_one_open_kiosk_order_per_phone()','execute')
  and not has_function_privilege('authenticated','public.enforce_one_open_kiosk_order_per_phone()','execute'),
  'API roles cannot directly execute the kiosk-order trigger helper'
);

select extensions.ok(
  exists (select 1 from public.audit_action_category where action='VISIT_CALLED' and category='operations')
  and exists (select 1 from public.audit_action_category where action='VISIT_RECALLED' and category='operations')
  and exists (select 1 from public.audit_action_category where action='VISIT_NO_SHOW' and category='operations')
  and exists (select 1 from public.audit_action_category where action='QUEUE_POSITION_RESTORED' and category='operations'),
  'queue hand-off and recovery actions are registered for immutable audit'
);

select extensions.ok(
  exists (select 1 from public.app_setting where key='ticket_prefixes' and value @> '{"men":"M","women":"W","reserved":["K","P"]}'::jsonb)
  and exists (select 1 from public.app_setting where key='one_active_ticket_per_phone'),
  'queue prefixes and kiosk phone policy are seeded without overwriting configured values'
);

select extensions.ok(
  position('MUST_CALL_FIRST' in pg_get_functiondef('public.start_queue_service_line(uuid,uuid,text)'::regprocedure)) > 0,
  'service start requires a completed Call step'
);

select extensions.ok(
  position('estimated_wait_min_at_payment' in pg_get_functiondef('public.assign_paid_visit_queue_seq()'::regprocedure)) > 0
  and position('estimated_wait_max_at_payment' in pg_get_functiondef('public.assign_paid_visit_queue_seq()'::regprocedure)) > 0,
  'payment-time wait range is derived and stored with the ticket'
);

select * from extensions.finish();
rollback;
