-- Close legacy entry points after Phase 1 queue flow has been migrated.

revoke all on function public.next_queue_seq(uuid) from public, anon, authenticated;
revoke all on function public.next_ticket_code(uuid, text) from public, anon, authenticated;
grant execute on function public.next_ticket_code(uuid, text) to service_role;
revoke all on function public.call_service_line(uuid, uuid, text) from public, anon, authenticated;
revoke all on function public.recall_service_line(uuid, uuid, text) from public, anon, authenticated;
revoke all on function public.no_show_service_line(uuid, uuid, text) from public, anon, authenticated;
revoke all on function public.start_queue_service_line(uuid, uuid, text) from public, anon, authenticated;
revoke all on function public.restore_queue_position(uuid, uuid, text) from public, anon, authenticated;
grant execute on function public.call_service_line(uuid, uuid, text) to service_role;
grant execute on function public.recall_service_line(uuid, uuid, text) to service_role;
grant execute on function public.no_show_service_line(uuid, uuid, text) to service_role;
grant execute on function public.start_queue_service_line(uuid, uuid, text) to service_role;
grant execute on function public.restore_queue_position(uuid, uuid, text) to service_role;

create or replace function public.confirm_visit(p_visit_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_visit public.visit%rowtype;
  v_paid bigint;
  v_code text;
  v_seq bigint;
  v_first_line_id uuid;
begin
  select * into v_visit from public.visit where id = p_visit_id and status = 'draft' for update;
  if not found then return jsonb_build_object('error', 'conflict', 'message', 'Visit not found or already confirmed.'); end if;
  select coalesce(sum(p.amount_ugx), 0) into v_paid
    from public.payment p where p.visit_id = p_visit_id and p.status = 'confirmed';
  if v_paid < v_visit.total_final_ugx then
    return jsonb_build_object('error', 'unpaid', 'message', 'Full confirmed payment is required before a ticket is issued.');
  end if;
  v_code := public.next_ticket_code(v_visit.business_day_id, case when v_visit.audience = 'women' then 'W' else 'M' end);
  v_seq := public.next_queue_seq(v_visit.business_day_id);
  update public.visit set status = 'queued', ticket_code = v_code, queue_seq = v_seq,
    original_queue_seq = v_seq, queued_at = coalesce(queued_at, now()), updated_at = now()
   where id = p_visit_id;
  select id into v_first_line_id from public.visit_service where visit_id = p_visit_id order by sequence_no limit 1;
  if v_first_line_id is not null then
    update public.visit_service set status = 'ready', ready_at = coalesce(ready_at, now())
     where id = v_first_line_id and status = 'blocked';
  end if;
  insert into public.activity_event (location_id, message)
  values (v_visit.location_id, 'Ticket ' || v_code || ' entered the queue');
  return jsonb_build_object('success', true, 'ticket_code', v_code, 'queue_seq', v_seq);
end;
$$;

create or replace function public.manager_start_called_queue_line(
  p_line_id uuid,
  p_actor_id uuid,
  p_staff_id uuid,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_actor public.app_user;
  v_staff public.app_user;
  v_line public.visit_service;
  v_visit public.visit;
  v_day public.business_day;
begin
  select * into v_actor from public.app_user where id = p_actor_id and status = 'active' and role = 'manager';
  select * into v_staff from public.app_user where id = p_staff_id and status = 'active' and role = 'staff';
  if v_actor.id is null or v_staff.id is null or v_actor.location_id <> v_staff.location_id or nullif(btrim(p_reason), '') is null then
    return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'Manager, stylist, and reason are required.');
  end if;
  select * into v_line from public.visit_service where id = p_line_id for update;
  if not found then return jsonb_build_object('success', false, 'code', 'NOT_FOUND', 'message', 'Service line not found.'); end if;
  select * into v_visit from public.visit where id = v_line.visit_id for update;
  if not found or v_visit.location_id <> v_actor.location_id or v_visit.queue_seq is null or v_line.status <> 'called' then
    return jsonb_build_object('success', false, 'code', 'CONFLICT', 'message', 'Only a called ticket in this location’s live queue can be started.');
  end if;
  if v_line.staff_user_id is not null and v_line.staff_user_id <> p_staff_id then
    return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'This ticket is assigned to another stylist.');
  end if;
  select * into v_day from public.business_day where id = v_visit.business_day_id;
  if not exists (select 1 from public.attendance a where a.staff_user_id = p_staff_id and a.business_date = v_day.business_date and a.clock_in is not null and a.clock_out is null and not a.on_break) then
    return jsonb_build_object('success', false, 'code', 'NOT_AVAILABLE', 'message', 'The selected stylist is not clocked in and available.');
  end if;
  if exists (select 1 from public.visit_service where staff_user_id = p_staff_id and status = 'in_progress') then
    return jsonb_build_object('success', false, 'code', 'ACTIVE_LINE_EXISTS', 'message', 'The selected stylist is already serving a customer.');
  end if;
  if exists (select 1 from public.staff_skill sk join public.service_variant sv on sv.service_id = sk.service_id where sv.id = v_line.service_variant_id)
     and not exists (select 1 from public.staff_skill sk join public.service_variant sv on sv.service_id = sk.service_id where sk.staff_user_id = p_staff_id and sv.id = v_line.service_variant_id) then
    return jsonb_build_object('success', false, 'code', 'SKILL_MISMATCH', 'message', 'The selected stylist does not have this service skill.');
  end if;
  if v_line.sequence_no > 1 and exists (select 1 from public.visit_service prior where prior.visit_id = v_visit.id and prior.sequence_no < v_line.sequence_no and prior.status not in ('done', 'skipped', 'cancelled')) then
    return jsonb_build_object('success', false, 'code', 'EARLIER_STEP_PENDING', 'message', 'An earlier service must finish first.');
  end if;
  insert into public.queue_override (visit_service_id, by_user_id, reason_code) values (p_line_id, p_actor_id, btrim(p_reason));
  update public.visit_service set status = 'in_progress', staff_user_id = p_staff_id, started_at = now() where id = p_line_id;
  update public.visit set status = 'in_service', updated_at = now() where id = v_visit.id;
  insert into public.audit_log (actor_id, actor_role, action, entity_type, entity_id, after, reason, business_day_id, category)
  values (p_actor_id, 'manager', 'QUEUE_OVERRIDE', 'visit_service', p_line_id::text,
    jsonb_build_object('ticket_code', v_visit.ticket_code, 'staff_user_id', p_staff_id, 'status', 'in_progress'),
    btrim(p_reason), v_visit.business_day_id, 'operations');
  insert into public.activity_event (location_id, message, actor_name)
  values (v_visit.location_id, v_actor.display_name || ' started called ticket ' || v_visit.ticket_code, v_actor.display_name);
  return jsonb_build_object('success', true, 'ticket_code', v_visit.ticket_code);
end;
$$;

revoke all on function public.confirm_visit(uuid) from public, anon, authenticated;
grant execute on function public.confirm_visit(uuid) to service_role;
revoke all on function public.manager_start_called_queue_line(uuid, uuid, uuid, text) from public, anon, authenticated;
grant execute on function public.manager_start_called_queue_line(uuid, uuid, uuid, text) to service_role;
