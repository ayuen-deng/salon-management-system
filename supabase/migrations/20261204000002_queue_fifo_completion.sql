-- Finish Phase 1 queue hand-off behavior. The previous migration is already
-- applied in local Docker, so this is forward-only and idempotent.

create or replace function public.assign_paid_visit_queue_seq()
returns trigger
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_visit public.visit%rowtype;
  v_paid bigint;
  v_code text;
  v_seq bigint;
  v_wait_minutes integer;
  v_staff_count integer;
begin
  select * into v_visit from public.visit where id = new.visit_id for update;
  if not found or v_visit.queue_seq is not null then return new; end if;

  select coalesce(sum(p.amount_ugx), 0) into v_paid
    from public.payment p where p.visit_id = v_visit.id and p.status = 'confirmed';
  if v_paid < v_visit.total_final_ugx then return new; end if;

  if v_visit.ticket_code is null or v_visit.ticket_code ~ '^A[0-9]+$' then
    v_code := public.next_ticket_code(v_visit.business_day_id,
      case when v_visit.audience = 'women' then 'W' else 'M' end);
  end if;
  v_seq := public.next_queue_seq(v_visit.business_day_id);

  select greatest(1, count(*)::integer) into v_staff_count
    from public.attendance a
    join public.business_day d on d.business_date = a.business_date and d.location_id = a.location_id
   where d.id = v_visit.business_day_id and a.clock_in is not null and a.clock_out is null and not a.on_break;

  select coalesce(sum(sv.expected_minutes), 0)::integer into v_wait_minutes
    from public.visit prior
    join public.visit_service line on line.visit_id = prior.id
    join public.service_variant sv on sv.id = line.service_variant_id
   where prior.business_day_id = v_visit.business_day_id
     and prior.queue_seq is not null and prior.queue_seq < v_seq
     and prior.status in ('queued', 'in_service')
     and line.status in ('ready', 'called', 'in_progress', 'blocked');

  update public.visit set
      ticket_code = coalesce(v_code, ticket_code),
      status = case when status = 'draft' then 'queued'::public.visit_status else status end,
      queue_seq = v_seq,
      original_queue_seq = coalesce(original_queue_seq, v_seq),
      queued_at = coalesce(queued_at, now()),
      estimated_wait_min_at_payment = greatest(0, floor(v_wait_minutes::numeric / v_staff_count * 0.8)::integer),
      estimated_wait_max_at_payment = greatest(0, ceil(v_wait_minutes::numeric / v_staff_count * 1.2)::integer),
      updated_at = now()
    where id = v_visit.id;
  return new;
end;
$$;

drop trigger if exists trg_assign_paid_visit_queue_seq on public.payment;
create trigger trg_assign_paid_visit_queue_seq
after insert or update of status, amount_ugx on public.payment
for each row execute function public.assign_paid_visit_queue_seq();

-- A stylist must announce a ticket before starting it. Calling out of FIFO
-- order requires a reason and creates the same immutable queue override record.
create or replace function public.call_service_line(
  p_line_id uuid,
  p_actor_id uuid,
  p_reason text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_actor public.app_user;
  v_line public.visit_service;
  v_visit public.visit;
  v_day public.business_day;
  v_destination text;
  v_first_eligible uuid;
begin
  select * into v_actor from public.app_user where id = p_actor_id and status = 'active';
  if not found or v_actor.role not in ('staff', 'receptionist', 'manager') then
    return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'You cannot call this ticket.');
  end if;
  select * into v_line from public.visit_service where id = p_line_id for update;
  if not found then return jsonb_build_object('success', false, 'code', 'NOT_FOUND', 'message', 'Service line not found.'); end if;
  select * into v_visit from public.visit where id = v_line.visit_id for update;
  if not found or v_visit.location_id <> v_actor.location_id or v_visit.queue_seq is null then
    return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'Ticket is not in this location’s paid queue.');
  end if;
  if v_line.status <> 'ready' then
    return jsonb_build_object('success', false, 'code', 'CONFLICT', 'message', 'Only a ready service can be called.');
  end if;
  select * into v_day from public.business_day where id = v_visit.business_day_id;

  if v_actor.role = 'staff' then
    if not exists (
      select 1 from public.attendance a where a.staff_user_id = p_actor_id
        and a.business_date = v_day.business_date and a.clock_in is not null and a.clock_out is null and not a.on_break
    ) then return jsonb_build_object('success', false, 'code', 'NOT_CLOCKED_IN', 'message', 'Clock in before calling a ticket.'); end if;
    if v_line.staff_user_id is not null and v_line.staff_user_id <> p_actor_id then
      return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'Ticket is assigned to another stylist.');
    end if;
    if v_line.staff_user_id is null and exists (
      select 1 from public.staff_skill sk join public.service_variant sv on sv.service_id = sk.service_id
       where sv.id = v_line.service_variant_id
    ) and not exists (
      select 1 from public.staff_skill sk join public.service_variant sv on sv.service_id = sk.service_id
       where sk.staff_user_id = p_actor_id and sv.id = v_line.service_variant_id
    ) then return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'You are not eligible for this service.'); end if;
  elsif nullif(btrim(p_reason), '') is null then
    return jsonb_build_object('success', false, 'code', 'REASON_REQUIRED', 'message', 'Add a reason when calling on someone’s behalf.');
  end if;

  if v_line.sequence_no > 1 and exists (
    select 1 from public.visit_service prior where prior.visit_id = v_line.visit_id
      and prior.sequence_no < v_line.sequence_no and prior.status not in ('done', 'skipped', 'cancelled')
  ) then return jsonb_build_object('success', false, 'code', 'EARLIER_STEP_PENDING', 'message', 'An earlier service must finish before this one is called.'); end if;

  if v_actor.role = 'staff' then
    select line.id into v_first_eligible
      from public.visit_service line
      join public.visit visit on visit.id = line.visit_id
      join public.service_variant variant on variant.id = line.service_variant_id
     where visit.business_day_id = v_visit.business_day_id and visit.queue_seq is not null
       and line.status = 'ready' and (line.staff_user_id = p_actor_id or line.staff_user_id is null)
       and (line.sequence_no = 1 or not exists (
         select 1 from public.visit_service prior where prior.visit_id = line.visit_id
           and prior.sequence_no < line.sequence_no and prior.status not in ('done', 'skipped', 'cancelled')
       ))
       and (not exists (select 1 from public.staff_skill sk where sk.service_id = variant.service_id) or exists (
         select 1 from public.staff_skill sk where sk.staff_user_id = p_actor_id and sk.service_id = variant.service_id
       ))
     order by visit.queue_seq, line.sequence_no limit 1;
  end if;
  if v_first_eligible is not null and v_first_eligible <> p_line_id and nullif(btrim(p_reason), '') is null then
    return jsonb_build_object('success', false, 'code', 'OUT_OF_ORDER_REASON_REQUIRED', 'message', 'Call the earliest eligible ticket or enter a reason for calling out of order.');
  end if;

  if nullif(btrim(p_reason), '') is not null then
    insert into public.queue_override (visit_service_id, by_user_id, reason_code)
    values (p_line_id, p_actor_id, btrim(p_reason));
  end if;
  update public.visit_service set status = 'called', called_at = now(), called_by = p_actor_id, call_count = 1
   where id = p_line_id;
  select coalesce(u.display_name, split_part(u.full_name, ' ', 1), 'Styling') into v_destination
    from public.app_user u where u.id = coalesce(v_line.staff_user_id, p_actor_id);
  insert into public.audit_log (actor_id, actor_role, action, entity_type, entity_id, after, reason, business_day_id, category)
  values (p_actor_id, v_actor.role::text, 'VISIT_CALLED', 'visit_service', p_line_id::text,
    jsonb_build_object('ticket_code', v_visit.ticket_code, 'destination', v_destination),
    nullif(btrim(p_reason), ''), v_visit.business_day_id, 'operations');
  return jsonb_build_object('success', true, 'ticket_code', v_visit.ticket_code, 'destination', v_destination);
end;
$$;

create or replace function public.start_queue_service_line(
  p_line_id uuid,
  p_actor_id uuid,
  p_reason text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_actor public.app_user;
  v_line public.visit_service;
  v_visit public.visit;
  v_day public.business_day;
  v_first_eligible uuid;
begin
  select * into v_actor from public.app_user where id = p_actor_id and status = 'active';
  if not found or v_actor.role <> 'staff' then return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'Only active staff can start their service line.'); end if;
  select * into v_line from public.visit_service where id = p_line_id for update;
  if not found then return jsonb_build_object('success', false, 'code', 'NOT_FOUND', 'message', 'Service line not found.'); end if;
  select * into v_visit from public.visit where id = v_line.visit_id for update;
  if not found or v_visit.location_id <> v_actor.location_id or v_visit.queue_seq is null then return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'This ticket is not in the paid queue.'); end if;
  if v_line.status <> 'called' then return jsonb_build_object('success', false, 'code', 'MUST_CALL_FIRST', 'message', 'Call the customer before starting service.'); end if;
  if v_line.staff_user_id is not null and v_line.staff_user_id <> p_actor_id then return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'This line is assigned to another stylist.'); end if;
  if v_line.staff_user_id is null and exists (
    select 1 from public.staff_skill sk join public.service_variant sv on sv.service_id = sk.service_id where sv.id = v_line.service_variant_id
  ) and not exists (
    select 1 from public.staff_skill sk join public.service_variant sv on sv.service_id = sk.service_id where sk.staff_user_id = p_actor_id and sv.id = v_line.service_variant_id
  ) then return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'You are not eligible for this service.'); end if;
  select * into v_day from public.business_day where id = v_visit.business_day_id;
  if not exists (select 1 from public.attendance a where a.staff_user_id = p_actor_id and a.business_date = v_day.business_date and a.clock_in is not null and a.clock_out is null and not a.on_break) then
    return jsonb_build_object('success', false, 'code', 'NOT_CLOCKED_IN', 'message', 'Clock in before starting a service.');
  end if;
  if exists (select 1 from public.visit_service where staff_user_id = p_actor_id and status = 'in_progress') then return jsonb_build_object('success', false, 'code', 'ACTIVE_LINE_EXISTS', 'message', 'Finish your current service first.'); end if;
  if v_line.sequence_no > 1 and exists (select 1 from public.visit_service prior where prior.visit_id = v_visit.id and prior.sequence_no < v_line.sequence_no and prior.status not in ('done', 'skipped', 'cancelled')) then
    return jsonb_build_object('success', false, 'code', 'EARLIER_STEP_PENDING', 'message', 'An earlier service must finish first.');
  end if;
  select candidate.id into v_first_eligible
    from public.visit_service candidate join public.visit candidate_visit on candidate_visit.id = candidate.visit_id
    join public.service_variant candidate_variant on candidate_variant.id = candidate.service_variant_id
   where candidate_visit.business_day_id = v_visit.business_day_id and candidate_visit.queue_seq is not null
     and candidate.status = 'called' and (candidate.staff_user_id = p_actor_id or candidate.staff_user_id is null)
     and (candidate.sequence_no = 1 or not exists (select 1 from public.visit_service prior where prior.visit_id = candidate.visit_id and prior.sequence_no < candidate.sequence_no and prior.status not in ('done', 'skipped', 'cancelled')))
     and (not exists (select 1 from public.staff_skill sk where sk.service_id = candidate_variant.service_id) or exists (select 1 from public.staff_skill sk where sk.staff_user_id = p_actor_id and sk.service_id = candidate_variant.service_id))
   order by candidate_visit.queue_seq, candidate.sequence_no limit 1;
  if v_first_eligible is not null and v_first_eligible <> p_line_id then
    if nullif(btrim(p_reason), '') is null then return jsonb_build_object('success', false, 'code', 'OUT_OF_ORDER_REASON_REQUIRED', 'message', 'Start the earliest called ticket or provide a reason.'); end if;
    insert into public.queue_override (visit_service_id, by_user_id, reason_code) values (p_line_id, p_actor_id, btrim(p_reason));
  elsif nullif(btrim(p_reason), '') is not null then
    insert into public.queue_override (visit_service_id, by_user_id, reason_code) values (p_line_id, p_actor_id, btrim(p_reason));
  end if;
  update public.visit_service set status = 'in_progress', staff_user_id = p_actor_id, started_at = now() where id = p_line_id;
  update public.visit set status = 'in_service', updated_at = now() where id = v_visit.id;
  insert into public.activity_event (location_id, message, actor_name) values (v_visit.location_id, v_actor.display_name || ' started ticket ' || v_visit.ticket_code, v_actor.display_name);
  return jsonb_build_object('success', true, 'ticket_code', v_visit.ticket_code);
end;
$$;

create or replace function public.restore_queue_position(p_visit_id uuid, p_actor_id uuid, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_actor public.app_user;
  v_visit public.visit;
begin
  select * into v_actor from public.app_user where id = p_actor_id and status = 'active' and role = 'manager';
  if not found or nullif(btrim(p_reason), '') is null then return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'Manager access and a reason are required.'); end if;
  select * into v_visit from public.visit where id = p_visit_id and location_id = v_actor.location_id for update;
  if not found or v_visit.original_queue_seq is null or v_visit.queue_seq is null or v_visit.status not in ('queued', 'in_service') then return jsonb_build_object('success', false, 'code', 'CONFLICT', 'message', 'Original queue position cannot be restored for this ticket.'); end if;
  if exists (select 1 from public.visit other where other.business_day_id = v_visit.business_day_id and other.queue_seq = v_visit.original_queue_seq and other.id <> v_visit.id) then
    return jsonb_build_object('success', false, 'code', 'POSITION_TAKEN', 'message', 'Original position has already been taken; contact support.');
  end if;
  update public.visit set queue_seq = original_queue_seq, needs_attention = false, updated_at = now() where id = v_visit.id;
  insert into public.audit_log (actor_id, actor_role, action, entity_type, entity_id, before, after, reason, business_day_id, category)
  values (p_actor_id, 'manager', 'QUEUE_POSITION_RESTORED', 'visit', v_visit.id::text,
    jsonb_build_object('queue_seq', v_visit.queue_seq), jsonb_build_object('queue_seq', v_visit.original_queue_seq), btrim(p_reason), v_visit.business_day_id, 'operations');
  return jsonb_build_object('success', true, 'queue_seq', v_visit.original_queue_seq);
end;
$$;

-- These functions take actor IDs explicitly and are called only from trusted
-- server repositories, never from an authenticated browser RPC directly.
revoke all on function public.assign_paid_visit_queue_seq() from public, anon, authenticated;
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
