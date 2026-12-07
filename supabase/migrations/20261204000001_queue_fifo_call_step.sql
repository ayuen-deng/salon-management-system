-- Queue FIFO and customer-call foundation.
-- queue_seq is allocated in the database transaction that confirms payment.
-- Ticket counters remain separate: K and P are system-reserved prefixes.

alter type public.service_line_status add value if not exists 'called';

alter table public.visit
  add column if not exists queue_seq bigint,
  add column if not exists original_queue_seq bigint,
  add column if not exists audience text not null default 'both',
  add column if not exists skip_count integer not null default 0,
  add column if not exists needs_attention boolean not null default false,
  add column if not exists estimated_wait_min_at_payment integer,
  add column if not exists estimated_wait_max_at_payment integer;

alter table public.visit alter column ticket_code drop not null;

alter table public.visit
  add constraint visit_audience_check check (audience in ('men', 'women', 'both')) not valid;

alter table public.visit
  validate constraint visit_audience_check;

alter table public.visit_service
  add column if not exists called_at timestamptz,
  add column if not exists called_by uuid references public.app_user(id),
  add column if not exists call_count integer not null default 0;

alter table public.visit_service
  add constraint visit_service_call_count_check check (call_count between 0 and 3) not valid;

alter table public.visit_service
  validate constraint visit_service_call_count_check;

-- Existing queue positions get a stable order once, then new positions are
-- allocated under a transaction advisory lock. Historical closed visits are
-- left untouched; active A tickets are migrated below without changing order.
with active_visits as (
  select v.id,
         row_number() over (
           partition by v.business_day_id
           order by v.queued_at nulls last, v.created_at, v.id
         ) as seq
  from public.visit v
  where v.ticket_code is not null
    and v.status in ('queued', 'in_service', 'ready_for_checkout', 'payment_pending', 'paid')
)
update public.visit v
set queue_seq = a.seq
from active_visits a
where v.id = a.id and v.queue_seq is null;

-- Infer the audience of existing active tickets from the first service line.
-- Mixed or unspecified services use the explicit 'both' value for review.
with first_service as (
  select distinct on (vs.visit_id)
         vs.visit_id, s.audience::text as audience
  from public.visit_service vs
  join public.service_variant sv on sv.id = vs.service_variant_id
  join public.service s on s.id = sv.service_id
  order by vs.visit_id, vs.sequence_no
)
update public.visit v
set audience = case when f.audience in ('men', 'women') then f.audience else 'both' end
from first_service f
where v.id = f.visit_id
  and v.status in ('queued', 'in_service', 'ready_for_checkout', 'payment_pending', 'paid');

-- Replace A on open tickets with M/W while keeping each audience's relative
-- queue order. Closed historical tickets retain their immutable old code.
with open_ticket_codes as (
  select v.id,
         v.business_day_id,
         case when v.audience = 'women' then 'W' else 'M' end as prefix,
         row_number() over (
           partition by v.business_day_id, case when v.audience = 'women' then 'W' else 'M' end
           order by v.queue_seq nulls last, v.queued_at nulls last, v.created_at, v.id
         ) as seq
  from public.visit v
  where v.status in ('queued', 'in_service', 'ready_for_checkout', 'payment_pending', 'paid')
    and v.ticket_code ~ '^A[0-9]+$'
)
update public.visit v
set ticket_code = c.prefix || lpad(c.seq::text, 2, '0')
from open_ticket_codes c
where v.id = c.id;

-- Set the next M/W ticket counter above any migrated active ticket.
insert into public.ticket_counter (business_day_id, prefix, next_seq)
select v.business_day_id, left(v.ticket_code, 1), max(substring(v.ticket_code from 2)::integer) + 2
from public.visit v
where v.ticket_code ~ '^[MW][0-9]+$'
group by v.business_day_id, left(v.ticket_code, 1)
on conflict (business_day_id, prefix)
do update set next_seq = greatest(public.ticket_counter.next_seq, excluded.next_seq);

create unique index if not exists idx_visit_business_day_queue_seq
  on public.visit (business_day_id, queue_seq)
  where queue_seq is not null;

-- Keep queue_seq inside the same transaction that inserts the final payment.
-- Paper entries have no payment row by design and enter through the paper form.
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
begin
  select * into v_visit from public.visit where id = new.visit_id for update;
  if not found or v_visit.queue_seq is not null then return new; end if;
  select coalesce(sum(p.amount_ugx), 0) into v_paid
    from public.payment p where p.visit_id = v_visit.id and p.status = 'confirmed';
  if v_paid >= v_visit.total_final_ugx then
    if v_visit.ticket_code is null or v_visit.ticket_code ~ '^A[0-9]+$' then
      v_code := public.next_ticket_code(v_visit.business_day_id,
        case when v_visit.audience = 'women' then 'W' else 'M' end);
    end if;
    update public.visit set ticket_code = coalesce(v_code, ticket_code),
      status = case when status = 'draft' then 'queued'::public.visit_status else status end,
      queue_seq = public.next_queue_seq(v_visit.business_day_id),
      queued_at = coalesce(queued_at, now()), updated_at = now()
    where id = v_visit.id;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_assign_paid_visit_queue_seq on public.payment;
create trigger trg_assign_paid_visit_queue_seq
after insert on public.payment
for each row execute function public.assign_paid_visit_queue_seq();

create or replace function public.assign_paper_visit_queue_seq()
returns trigger
language plpgsql
security definer
set search_path = public, auth
as $$
begin
  if new.queue_seq is null and new.entered_via = 'paper' and new.ticket_code is not null
     and new.status in ('queued', 'paid') then
    new.queue_seq := public.next_queue_seq(new.business_day_id);
    new.queued_at := coalesce(new.queued_at, now());
  end if;
  return new;
end;
$$;

drop trigger if exists trg_assign_paper_visit_queue_seq on public.visit;
create trigger trg_assign_paper_visit_queue_seq
before insert or update on public.visit
for each row execute function public.assign_paper_visit_queue_seq();

-- Kiosk orders use an order code while unpaid; enforce one open order per
-- normalized phone in the database, including concurrent tablet submissions.
create or replace function public.enforce_one_open_kiosk_order_per_phone()
returns trigger
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_phone text;
  v_enabled boolean := true;
begin
  if new.created_via <> 'desk_tablet' or new.status <> 'draft' then return new; end if;
  v_phone := coalesce(new.draft_phone_e164, '');
  if v_phone = '' then return new; end if;
  perform pg_advisory_xact_lock(hashtextextended('mzuri-phone:' || new.location_id::text || ':' || v_phone, 0));
  select coalesce((s.value #>> '{}')::boolean, true) into v_enabled
    from public.app_setting s where s.location_id = new.location_id and s.key = 'one_active_ticket_per_phone';
  if not v_enabled then return new; end if;
  if exists (
    select 1 from public.visit v
    left join public.customer c on c.id = v.customer_id
    where v.id <> coalesce(new.id, gen_random_uuid())
      and v.location_id = new.location_id
      and coalesce(v.draft_phone_e164, c.phone_e164) = v_phone
      and v.status in ('draft', 'queued', 'in_service', 'payment_pending', 'paid')
  ) then
    raise exception using errcode = '23505', message = 'ONE_ACTIVE_TICKET_PER_PHONE';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_one_open_kiosk_order_per_phone on public.visit;
create trigger trg_one_open_kiosk_order_per_phone
before insert or update of draft_phone_e164, status on public.visit
for each row execute function public.enforce_one_open_kiosk_order_per_phone();

insert into public.app_setting (location_id, key, value)
select l.id, seed.key, seed.value
from public.location l
cross join (values
  ('ticket_prefixes', '{"men":"M","women":"W","reserved":["K","P"]}'::jsonb),
  ('one_active_ticket_per_phone', 'true'::jsonb),
  ('call_timeout_minutes', '5'::jsonb),
  ('max_recalls', '2'::jsonb),
  ('auto_no_show_enabled', 'false'::jsonb)
) as seed(key, value)
on conflict (location_id, key) do nothing;

insert into public.audit_action_category (action, category) values
  ('VISIT_CALLED', 'operations'),
  ('VISIT_RECALLED', 'operations'),
  ('VISIT_NO_SHOW', 'operations'),
  ('QUEUE_POSITION_RESTORED', 'operations'),
  ('QUEUE_OVERRIDE', 'operations')
on conflict (action) do nothing;

create or replace function public.next_queue_seq(p_business_day_id uuid)
returns bigint
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_next bigint;
begin
  perform pg_advisory_xact_lock(hashtextextended('mzuri-queue:' || p_business_day_id::text, 0));
  select coalesce(max(v.queue_seq), 0) + 1
    into v_next
    from public.visit v
   where v.business_day_id = p_business_day_id;
  return v_next;
end;
$$;

create or replace function public.next_ticket_code(p_business_day_id uuid, p_prefix text default 'M')
returns text
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_seq integer;
  v_prefix text := upper(btrim(p_prefix));
begin
  if v_prefix !~ '^[A-Z]$' then
    raise exception 'Ticket prefix must be one letter';
  end if;
  if v_prefix not in ('M', 'W', 'K', 'P') then
    raise exception 'Ticket prefix is not configured';
  end if;

  insert into public.ticket_counter (business_day_id, prefix, next_seq)
  values (p_business_day_id, v_prefix, 2)
  on conflict (business_day_id, prefix)
  do update set next_seq = public.ticket_counter.next_seq + 1
  returning next_seq - 1 into v_seq;

  return v_prefix || lpad(v_seq::text, 2, '0');
end;
$$;

-- Legacy confirmation RPC: payment is recorded separately, so ticket ordering
-- is assigned only when the confirmed payment trigger sees a fully paid visit.
create or replace function public.confirm_visit(p_visit_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_visit public.visit%rowtype;
  v_code text;
  v_first_line_id uuid;
  v_prefix text;
begin
  select * into v_visit from public.visit where id = p_visit_id and status = 'draft' for update;
  if not found then
    return jsonb_build_object('error', 'conflict', 'message', 'Visit not found or already confirmed.');
  end if;
  v_prefix := case when v_visit.audience = 'women' then 'W' else 'M' end;
  v_code := public.next_ticket_code(v_visit.business_day_id, v_prefix);
  update public.visit set status = 'queued', ticket_code = v_code, queued_at = now(), updated_at = now()
   where id = p_visit_id;
  select id into v_first_line_id from public.visit_service where visit_id = p_visit_id order by sequence_no limit 1;
  if v_first_line_id is not null then
    update public.visit_service set status = 'ready', ready_at = now() where id = v_first_line_id;
  end if;
  insert into public.activity_event (location_id, message)
  values (v_visit.location_id, 'Ticket ' || v_code || ' entered the queue');
  return jsonb_build_object('success', true, 'ticket_code', v_code);
end;
$$;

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
begin
  select * into v_actor from public.app_user where id = p_actor_id and status = 'active';
  if not found or v_actor.role not in ('staff', 'receptionist', 'manager') then
    return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'You cannot call this ticket.');
  end if;

  select * into v_line from public.visit_service where id = p_line_id for update;
  if not found then
    return jsonb_build_object('success', false, 'code', 'NOT_FOUND', 'message', 'Service line not found.');
  end if;
  select * into v_visit from public.visit where id = v_line.visit_id for update;
  if v_visit.location_id <> v_actor.location_id then
    return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'Ticket belongs to another location.');
  end if;
  if v_line.status <> 'ready' then
    return jsonb_build_object('success', false, 'code', 'CONFLICT', 'message', 'Only a ready service can be called.');
  end if;
  select * into v_day from public.business_day where id = v_visit.business_day_id;

  if v_actor.role = 'staff' then
    if not exists (
      select 1 from public.attendance a
       where a.staff_user_id = p_actor_id and a.business_date = v_day.business_date
         and a.clock_in is not null and a.clock_out is null and not a.on_break
    ) then
      return jsonb_build_object('success', false, 'code', 'NOT_CLOCKED_IN', 'message', 'Clock in before calling a ticket.');
    end if;
    if v_line.staff_user_id is not null and v_line.staff_user_id <> p_actor_id then
      return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'Ticket is assigned to another stylist.');
    end if;
    if v_line.staff_user_id is null then
      if not exists (
        select 1 from public.staff_skill sk
        join public.service_variant sv on sv.id = v_line.service_variant_id
        where sk.staff_user_id = p_actor_id and sk.service_id = sv.service_id
      ) then
        return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'You are not eligible for this service.');
      end if;
      update public.visit_service set staff_user_id = p_actor_id where id = p_line_id;
      v_line.staff_user_id := p_actor_id;
    end if;
  elsif nullif(btrim(p_reason), '') is null then
    return jsonb_build_object('success', false, 'code', 'REASON_REQUIRED', 'message', 'Add a reason when calling on someone’s behalf.');
  end if;

  if v_line.sequence_no > 1 and not exists (
    select 1 from public.visit_service prior
     where prior.visit_id = v_line.visit_id and prior.sequence_no < v_line.sequence_no
       and prior.status not in ('done', 'skipped', 'cancelled')
  ) then
    null;
  elsif v_line.sequence_no > 1 then
    return jsonb_build_object('success', false, 'code', 'EARLIER_STEP_PENDING', 'message', 'An earlier service must finish before this one is called.');
  end if;

  update public.visit_service
     set status = 'called', called_at = now(), called_by = p_actor_id, call_count = 1
   where id = p_line_id;
  select coalesce(u.display_name, split_part(u.full_name, ' ', 1), 'Styling')
    into v_destination from public.app_user u where u.id = v_line.staff_user_id;

  insert into public.audit_log (actor_id, actor_role, action, entity_type, entity_id, after, reason, business_day_id, category)
  values (p_actor_id, v_actor.role::text, 'VISIT_CALLED', 'visit_service', p_line_id::text,
          jsonb_build_object('ticket_code', v_visit.ticket_code, 'destination', v_destination),
          case when v_actor.role in ('manager', 'receptionist') then btrim(p_reason) else null end,
          v_visit.business_day_id, 'operations');

  return jsonb_build_object('success', true, 'ticket_code', v_visit.ticket_code, 'destination', v_destination);
end;
$$;

create or replace function public.recall_service_line(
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
  v_max_recalls integer := 2;
begin
  select * into v_actor from public.app_user where id = p_actor_id and status = 'active';
  if not found or v_actor.role not in ('staff', 'receptionist', 'manager') then
    return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'You cannot recall this ticket.');
  end if;
  select * into v_line from public.visit_service where id = p_line_id for update;
  if not found then
    return jsonb_build_object('success', false, 'code', 'NOT_FOUND', 'message', 'Called ticket not found.');
  end if;
  select * into v_visit from public.visit where id = v_line.visit_id for update;
  if not found or v_visit.location_id <> v_actor.location_id then
    return jsonb_build_object('success', false, 'code', 'NOT_FOUND', 'message', 'Called ticket not found.');
  end if;
  if v_line.status <> 'called' or (v_actor.role = 'staff' and v_line.staff_user_id <> p_actor_id) then
    return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'Only the assigned stylist or reception can recall this ticket.');
  end if;
  select coalesce((s.value #>> '{}')::integer, 2) into v_max_recalls
    from public.app_setting s where s.location_id = v_actor.location_id and s.key = 'max_recalls';
  if v_line.call_count >= least(greatest(v_max_recalls, 1), 3) then
    return jsonb_build_object('success', false, 'code', 'RECALL_LIMIT', 'message', 'The maximum number of recalls has been reached.');
  end if;
  if v_actor.role in ('manager', 'receptionist') and nullif(btrim(p_reason), '') is null then
    return jsonb_build_object('success', false, 'code', 'REASON_REQUIRED', 'message', 'Add a reason to recall on someone’s behalf.');
  end if;
  update public.visit_service set called_at = now(), called_by = p_actor_id, call_count = call_count + 1 where id = p_line_id;
  insert into public.audit_log (actor_id, actor_role, action, entity_type, entity_id, after, reason, business_day_id, category)
  values (p_actor_id, v_actor.role::text, 'VISIT_RECALLED', 'visit_service', p_line_id::text,
          jsonb_build_object('ticket_code', v_visit.ticket_code, 'call_count', v_line.call_count + 1),
          nullif(btrim(p_reason), ''), v_visit.business_day_id, 'operations');
  return jsonb_build_object('success', true, 'ticket_code', v_visit.ticket_code, 'call_count', v_line.call_count + 1);
end;
$$;

create or replace function public.no_show_service_line(
  p_line_id uuid,
  p_actor_id uuid,
  p_reason text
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
  v_next_seq bigint;
  v_skip_count integer;
begin
  select * into v_actor from public.app_user where id = p_actor_id and status = 'active';
  if not found or v_actor.role not in ('staff', 'receptionist', 'manager') or nullif(btrim(p_reason), '') is null then
    return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'A permitted actor and reason are required.');
  end if;
  select * into v_line from public.visit_service where id = p_line_id for update;
  if not found then
    return jsonb_build_object('success', false, 'code', 'NOT_FOUND', 'message', 'Ticket not found.');
  end if;
  select * into v_visit from public.visit where id = v_line.visit_id for update;
  if not found or v_visit.location_id <> v_actor.location_id or v_line.status not in ('ready', 'called') then
    return jsonb_build_object('success', false, 'code', 'CONFLICT', 'message', 'Only a waiting or called ticket can be marked no-show.');
  end if;
  if v_actor.role = 'staff' and v_line.staff_user_id <> p_actor_id then
    return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'Only the assigned stylist can mark this ticket no-show.');
  end if;
  v_skip_count := v_visit.skip_count + 1;
  v_next_seq := public.next_queue_seq(v_visit.business_day_id);
  update public.visit set queue_seq = v_next_seq, skip_count = v_skip_count,
      needs_attention = (v_skip_count >= 2), status = 'queued', updated_at = now()
   where id = v_visit.id;
  update public.visit_service set status = 'ready', ready_at = now(), called_at = null,
      called_by = null, call_count = 0
   where id = p_line_id;
  insert into public.audit_log (actor_id, actor_role, action, entity_type, entity_id, after, reason, business_day_id, category)
  values (p_actor_id, v_actor.role::text, 'VISIT_NO_SHOW', 'visit', v_visit.id::text,
          jsonb_build_object('ticket_code', v_visit.ticket_code, 'queue_seq', v_next_seq, 'skip_count', v_skip_count),
          btrim(p_reason), v_visit.business_day_id, 'operations');
  return jsonb_build_object('success', true, 'queue_seq', v_next_seq, 'skip_count', v_skip_count, 'needs_attention', v_skip_count >= 2);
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
  if not found or v_actor.role <> 'staff' then
    return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'Only active staff can start their service line.');
  end if;
  select * into v_line from public.visit_service where id = p_line_id for update;
  if not found then return jsonb_build_object('success', false, 'code', 'NOT_FOUND', 'message', 'Service line not found.'); end if;
  select * into v_visit from public.visit where id = v_line.visit_id for update;
  if not found or v_visit.location_id <> v_actor.location_id or v_visit.queue_seq is null then
    return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'This ticket is not in the paid queue.');
  end if;
  if v_line.status not in ('ready', 'called') then
    return jsonb_build_object('success', false, 'code', 'CONFLICT', 'message', 'This service is not ready to start.');
  end if;
  if v_line.staff_user_id is not null and v_line.staff_user_id <> p_actor_id then
    return jsonb_build_object('success', false, 'code', 'FORBIDDEN', 'message', 'This line is assigned to another stylist.');
  end if;
  select * into v_day from public.business_day where id = v_visit.business_day_id;
  if not exists (
    select 1 from public.attendance a
     where a.staff_user_id = p_actor_id and a.business_date = v_day.business_date
       and a.clock_in is not null and a.clock_out is null and not a.on_break
  ) then
    return jsonb_build_object('success', false, 'code', 'NOT_CLOCKED_IN', 'message', 'Clock in before starting a service.');
  end if;
  if exists (select 1 from public.visit_service where staff_user_id = p_actor_id and status = 'in_progress') then
    return jsonb_build_object('success', false, 'code', 'ACTIVE_LINE_EXISTS', 'message', 'Finish your current service first.');
  end if;
  if v_line.sequence_no > 1 and exists (
    select 1 from public.visit_service prior where prior.visit_id = v_visit.id
      and prior.sequence_no < v_line.sequence_no and prior.status not in ('done', 'skipped', 'cancelled')
  ) then
    return jsonb_build_object('success', false, 'code', 'EARLIER_STEP_PENDING', 'message', 'An earlier service must finish first.');
  end if;

  select candidate.id into v_first_eligible
    from public.visit_service candidate
    join public.visit candidate_visit on candidate_visit.id = candidate.visit_id
    join public.service_variant candidate_variant on candidate_variant.id = candidate.service_variant_id
   where candidate_visit.business_day_id = v_visit.business_day_id
     and candidate_visit.queue_seq is not null
     and candidate.status in ('ready', 'called')
     and (candidate.staff_user_id = p_actor_id or candidate.staff_user_id is null)
     and (candidate.sequence_no = 1 or not exists (
       select 1 from public.visit_service prior
        where prior.visit_id = candidate.visit_id and prior.sequence_no < candidate.sequence_no
          and prior.status not in ('done', 'skipped', 'cancelled')
     ))
     and (not exists (select 1 from public.staff_skill sk where sk.staff_user_id = p_actor_id)
          or exists (select 1 from public.staff_skill sk where sk.staff_user_id = p_actor_id and sk.service_id = candidate_variant.service_id))
   order by candidate_visit.queue_seq, candidate.sequence_no
   limit 1;
  if v_first_eligible is not null and v_first_eligible <> p_line_id then
    if nullif(btrim(p_reason), '') is null then
      return jsonb_build_object('success', false, 'code', 'OUT_OF_ORDER_REASON_REQUIRED', 'message', 'Start the earliest eligible ticket, or provide a reason to start this ticket out of order.');
    end if;
    insert into public.queue_override (visit_service_id, by_user_id, reason_code)
    values (p_line_id, p_actor_id, btrim(p_reason));
  elsif nullif(btrim(p_reason), '') is not null then
    insert into public.queue_override (visit_service_id, by_user_id, reason_code)
    values (p_line_id, p_actor_id, btrim(p_reason));
  end if;

  update public.visit_service set status = 'in_progress', staff_user_id = p_actor_id, started_at = now()
   where id = p_line_id;
  update public.visit set status = 'in_service', updated_at = now() where id = v_visit.id;
  insert into public.activity_event (location_id, message, actor_name)
  values (v_visit.location_id, v_actor.display_name || ' started ticket ' || v_visit.ticket_code, v_actor.display_name);
  return jsonb_build_object('success', true, 'ticket_code', v_visit.ticket_code);
end;
$$;

-- Service-role calls use explicit actor IDs; deny browser roles direct access.
revoke all on function public.next_queue_seq(uuid) from public, anon, authenticated;
revoke all on function public.assign_paid_visit_queue_seq() from public, anon, authenticated;
revoke all on function public.assign_paper_visit_queue_seq() from public, anon, authenticated;
revoke all on function public.call_service_line(uuid, uuid, text) from public, anon;
revoke all on function public.recall_service_line(uuid, uuid, text) from public, anon;
revoke all on function public.no_show_service_line(uuid, uuid, text) from public, anon;
revoke all on function public.start_queue_service_line(uuid, uuid, text) from public, anon;
grant execute on function public.call_service_line(uuid, uuid, text) to service_role, authenticated;
grant execute on function public.recall_service_line(uuid, uuid, text) to service_role, authenticated;
grant execute on function public.no_show_service_line(uuid, uuid, text) to service_role, authenticated;
grant execute on function public.start_queue_service_line(uuid, uuid, text) to service_role, authenticated;

