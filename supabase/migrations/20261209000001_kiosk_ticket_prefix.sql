-- Keep kiosk payment ticket issuance compatible with the M/W/K/P allocator.
-- A is a retired legacy prefix; K is reserved for tickets issued from kiosk orders.
create or replace function public.confirm_reception_kiosk_order(
  p_order_id uuid,p_actor_id uuid,p_customer_first_name text,p_phone text,
  p_lines jsonb,p_discount_ugx bigint,p_discount_reason text,
  p_method text,p_provider_reference text,p_idempotency_key text,p_number_read_back boolean
)
returns jsonb language plpgsql security definer set search_path=pg_catalog,public,auth as $$
declare
  actor public.app_user%rowtype; target public.visit%rowtype; day public.business_day%rowtype;
  cust public.customer%rowtype; line jsonb; variant public.service_variant%rowtype; svc public.service%rowtype;
  ticket text; total bigint:=0; total_list bigint:=0; discount bigint:=coalesce(p_discount_ugx,0); seq integer:=0;
  first_line boolean; receipt_id uuid:=gen_random_uuid(); receipt_number text; settings jsonb; snap jsonb;
  new_phone text; names integer; prior_ticket text; prior_receipt uuid; prior_receipt_no text; prior_amount bigint;
begin
  select * into actor from public.app_user where id=p_actor_id and status='active' and role in ('manager','receptionist');
  if not found then raise exception 'forbidden' using errcode='42501'; end if;
  if p_idempotency_key is null or length(p_idempotency_key)<16 or length(p_idempotency_key)>100 then
    raise exception 'Invalid payment request';
  end if;
  -- Serialize retries for this order so a simultaneous retry returns the committed
  -- receipt instead of reporting that the draft is no longer pending.
  perform pg_advisory_xact_lock(hashtextextended('kiosk_reception_payment:'||p_order_id::text,0));
  select v.ticket_code,r.id,r.receipt_no,p.amount_ugx into prior_ticket,prior_receipt,prior_receipt_no,prior_amount
    from public.payment p join public.visit v on v.id=p.visit_id left join public.receipt r on r.visit_id=v.id
   where p.idempotency_key=p_idempotency_key and p.visit_id=p_order_id limit 1;
  if found then return jsonb_build_object('success',true,'visit_id',p_order_id,'ticket_code',prior_ticket,
    'receipt_id',prior_receipt,'receipt_number',prior_receipt_no,'total_final_ugx',prior_amount); end if;
  select * into target from public.visit where id=p_order_id and location_id=actor.location_id
   and created_via='desk_tablet' and status='draft' for update;
  if not found then return jsonb_build_object('success',false,'code','NOT_PENDING','message','This order is no longer waiting.'); end if;
  if target.claimed_by is distinct from p_actor_id or target.claimed_at < now()-interval '2 minutes' then
    return jsonb_build_object('success',false,'code','CLAIM_REQUIRED','message','Reopen this order to claim it before confirming payment.'); end if;
  if p_number_read_back is not true then return jsonb_build_object('success',false,'code','READBACK_REQUIRED','message','Confirm that you read the phone number back to the customer.'); end if;
  if p_method not in ('cash','mobile_money') or (p_method='mobile_money' and nullif(btrim(p_provider_reference),'') is null) then
    return jsonb_build_object('success',false,'code','PAYMENT_DETAILS','message','Choose a payment method and enter the Mobile Money reference.'); end if;
  if discount<0 then return jsonb_build_object('success',false,'code','INVALID_DISCOUNT','message','Discount cannot be negative.'); end if;
  if discount>10000 and not exists (
    select 1 from public.approval_request ar where ar.kind='discount' and ar.status='approved'
      and ar.payload->>'visit_id'=target.id::text
      and coalesce((ar.payload->>'decided_amount_ugx')::bigint,0)>=discount
  ) then return jsonb_build_object('success',false,'code','DISCOUNT_APPROVAL_REQUIRED','message','A manager must approve this discount before payment.'); end if;
  if p_lines is null or jsonb_typeof(p_lines)<>'array' or jsonb_array_length(p_lines)=0 then return jsonb_build_object('success',false,'code','LINES_REQUIRED','message','Add at least one service before payment.'); end if;
  new_phone:=public.normalize_ug_phone(coalesce(p_phone,''));
  if new_phone !~ '^\+2567[0-9]{8}$' then return jsonb_build_object('success',false,'code','INVALID_PHONE','message','Enter a valid Uganda mobile number.'); end if;
  if nullif(btrim(p_customer_first_name),'') is null then return jsonb_build_object('success',false,'code','INVALID_NAME','message','Enter the customer first name.'); end if;
  select * into day from public.business_day where id=target.business_day_id and status='open' for update;
  if not found then return jsonb_build_object('success',false,'code','DAY_CLOSED','message','The business day is closed.'); end if;
  select count(*) into names from public.customer where location_id=actor.location_id and phone_e164=new_phone and merged_into is null;
  if names>1 then return jsonb_build_object('success',false,'code','CUSTOMER_AMBIGUOUS','message','More than one customer profile uses this phone. Ask a manager to resolve it.'); end if;
  select * into cust from public.customer where location_id=actor.location_id and phone_e164=new_phone and merged_into is null limit 1;
  for line in select value from jsonb_array_elements(p_lines) loop
    select sv.* into variant from public.service_variant sv join public.service s on s.id=sv.service_id
     where sv.id=(line->>'variant_id')::uuid and sv.active and s.active and s.location_id=actor.location_id;
    if not found then return jsonb_build_object('success',false,'code','CATALOGUE_CHANGED','message','A selected service is no longer available. Review the services and try again.'); end if;
    if coalesce((line->>'price_ugx')::bigint,variant.list_price_ugx) < variant.min_price_ugx
      or coalesce((line->>'price_ugx')::bigint,variant.list_price_ugx) > variant.max_price_ugx then
      return jsonb_build_object('success',false,'code','PRICE_OUT_OF_RANGE','message','A negotiated service price is outside the approved range.');
    end if;
    if coalesce((line->>'price_ugx')::bigint,variant.list_price_ugx) <> variant.list_price_ugx
      and nullif(btrim(line->>'custom_price_reason'),'') is null then
      return jsonb_build_object('success',false,'code','PRICE_REASON_REQUIRED','message','Add a reason for each negotiated service price.');
    end if;
    if nullif(line->>'preferred_stylist_id','') is not null and not exists (
      select 1 from public.attendance a join public.staff_skill sk on sk.staff_user_id=a.staff_user_id
       where a.staff_user_id=(line->>'preferred_stylist_id')::uuid and sk.service_id=variant.service_id
        and a.business_date=day.business_date and a.clock_in is not null and a.clock_out is null and not a.on_break
    ) then return jsonb_build_object('success',false,'code','NO_ELIGIBLE_STAFF','message','The selected stylist is not clocked in or is not eligible for this service.'); end if;
    if nullif(line->>'preferred_stylist_id','') is null and not exists (
      select 1 from public.attendance a join public.app_user u on u.id=a.staff_user_id
       where a.business_date=day.business_date and a.location_id=actor.location_id and a.clock_in is not null and a.clock_out is null and not a.on_break
        and u.role='staff' and u.status='active'
        and (not exists (select 1 from public.staff_skill where staff_user_id=a.staff_user_id) or exists (select 1 from public.staff_skill where staff_user_id=a.staff_user_id and service_id=variant.service_id))
    ) then return jsonb_build_object('success',false,'code','NO_ELIGIBLE_STAFF','message','No clocked-in stylist is eligible for one of these services.'); end if;
    total_list:=total_list+variant.list_price_ugx;
    total:=total+coalesce((line->>'price_ugx')::bigint,variant.list_price_ugx);
  end loop;
  if discount>=total then return jsonb_build_object('success',false,'code','INVALID_DISCOUNT','message','Discount must be less than the service total.'); end if;
  if cust.id is null then
    insert into public.customer(organization_id,location_id,phone_e164,first_name,created_by)
    values(actor.organization_id,actor.location_id,new_phone,initcap(regexp_replace(btrim(p_customer_first_name),'\s+',' ','g')),p_actor_id) returning * into cust;
  end if;
  delete from public.visit_service where visit_id=target.id;
  for line in select value from jsonb_array_elements(p_lines) loop
    select sv.* into variant from public.service_variant sv join public.service s on s.id=sv.service_id
      where sv.id=(line->>'variant_id')::uuid and sv.active and s.active and s.location_id=actor.location_id;
    select * into svc from public.service where id=variant.service_id;
    seq:=seq+1; first_line:=seq=1 or coalesce((line->>'concurrent_with_previous')::boolean,false);
    insert into public.visit_service(visit_id,service_variant_id,staff_user_id,preferred_staff_id,assignment_mode,sequence_no,status,list_price_ugx,discount_ugx,final_price_ugx,price_source,ready_at)
    values(target.id,variant.id,nullif(line->>'preferred_stylist_id','')::uuid,nullif(line->>'preferred_stylist_id','')::uuid,
      case when nullif(line->>'preferred_stylist_id','') is null then 'any'::public.assignment_mode else 'strict'::public.assignment_mode end,
      seq,case when first_line then 'ready'::public.service_line_status else 'blocked'::public.service_line_status end,
      variant.list_price_ugx,variant.list_price_ugx-coalesce((line->>'price_ugx')::bigint,variant.list_price_ugx),
      coalesce((line->>'price_ugx')::bigint,variant.list_price_ugx),
      case when coalesce((line->>'price_ugx')::bigint,variant.list_price_ugx)<>variant.list_price_ugx then 'custom'::public.price_source_type else 'catalogue'::public.price_source_type end,
      case when first_line then now() else null end);
  end loop;
  ticket:=public.next_ticket_code(day.id,'K');
  update public.visit set customer_id=cust.id,status='queued',ticket_code=ticket,queued_at=now(),claimed_by=null,claimed_at=null,
   total_list_ugx=total_list,total_discount_ugx=(total_list-total)+discount,total_final_ugx=total-discount,updated_at=now(),version=version+1
   where id=target.id;
  if discount>0 then
    insert into public.discount(visit_id,kind,amount_ugx,reason_code,applied_by)
    values(target.id,'fixed',discount,coalesce(nullif(btrim(p_discount_reason),''),'Reception discount'),p_actor_id);
  end if;
  insert into public.payment(organization_id,location_id,visit_id,business_day_id,method,provider,amount_ugx,status,confirmation_level,provider_reference,idempotency_key,recorded_by)
  values(actor.organization_id,actor.location_id,target.id,day.id,case when p_method='mobile_money' then 'mobile_money'::public.payment_method else 'cash'::public.payment_method end,
   case when p_method='mobile_money' then 'mtn_airtel_manual' else 'manual' end,total-discount,'confirmed',
   case when p_method='cash' then 'confirmed_via_provider'::public.confirmation_level else 'attested'::public.confirmation_level end,
   nullif(btrim(p_provider_reference),''),p_idempotency_key,p_actor_id);
  select coalesce(jsonb_object_agg(key,case when jsonb_typeof(value)='string' then to_jsonb(value#>>'{}') else value end),'{}'::jsonb) into settings
   from public.app_setting where location_id=actor.location_id and key in ('salon_name','location_name','receipt_address','receipt_phone','receipt_footer','receipt_fiscal_disclaimer_enabled');
  receipt_number:='REC-'||lpad(nextval('public.receipt_no_seq')::text,8,'0');
  select jsonb_build_object('id',receipt_id,'receipt_no',receipt_number,'visit_id',target.id,'ticket_code',ticket,
    'customer_first_name',split_part(cust.first_name,' ',1),'issued_at',now(),'salon_name',coalesce(settings->>'salon_name','Mzuri Unisex Salon'),
    'location_name',coalesce(settings->>'location_name','Mbarara'),'receipt_address',coalesce(settings->>'receipt_address',''),
    'receipt_phone',coalesce(settings->>'receipt_phone',''),'receipt_footer',coalesce(settings->>'receipt_footer',''),
    'fiscal_disclaimer_enabled',coalesce((settings->>'receipt_fiscal_disclaimer_enabled')::boolean,true),
    'lines',(select jsonb_agg(jsonb_build_object('service_name',s.name,'variant_name',sv.name,'final_price_ugx',vs.final_price_ugx) order by vs.sequence_no)
       from public.visit_service vs join public.service_variant sv on sv.id=vs.service_variant_id join public.service s on s.id=sv.service_id where vs.visit_id=target.id),
    'payments',jsonb_build_array(jsonb_build_object('method',case when p_method='mobile_money' then 'momo' else 'cash' end,'amount_ugx',total-discount,'provider_reference',nullif(btrim(p_provider_reference),''))),
    'subtotal_ugx',total_list,'total_discount_ugx',(total_list-total)+discount,'total_final_ugx',total-discount,
    'payment_method',case when p_method='mobile_money' then 'momo' else 'cash' end,'payment_status','confirmed','provider_reference',nullif(btrim(p_provider_reference),''),'print_count',1,'is_duplicate',false) into snap;
  insert into public.receipt(id,location_id,visit_id,receipt_no,issued_at,issued_by,snapshot)
   values(receipt_id,actor.location_id,target.id,receipt_number,now(),p_actor_id,snap);
  insert into public.activity_event(location_id,message,actor_name,entity_link)
   values(actor.location_id,'Kiosk order '||target.order_code||' paid and queued as '||ticket,actor.display_name,'/reception/visits');
  insert into public.audit_log(actor_id,actor_role,action,entity_type,entity_id,after,reason,business_day_id,category)
   values(p_actor_id,actor.role::text,'KIOSK_ORDER_PAYMENT_CONFIRMED','visit',target.id::text,
    jsonb_build_object('order_code',target.order_code,'ticket_code',ticket,'amount_ugx',total-discount,'receipt_no',receipt_number,
      'custom_price_reasons',(select coalesce(jsonb_agg(jsonb_build_object('variant_id',item->>'variant_id','price_ugx',item->>'price_ugx','reason',item->>'custom_price_reason')),'[]'::jsonb) from jsonb_array_elements(p_lines) as x(item) where nullif(item->>'custom_price_reason','') is not null)),
    'Kiosk order paid at reception',day.id,'money');
  return jsonb_build_object('success',true,'visit_id',target.id,'ticket_code',ticket,'receipt_id',receipt_id,'receipt_number',receipt_number,
    'total_list_ugx',total,'total_discount_ugx',discount,'total_final_ugx',total-discount);
end; $$;

revoke all on function public.confirm_reception_kiosk_order(uuid,uuid,text,text,jsonb,bigint,text,text,text,text,boolean) from public, anon, authenticated;
grant execute on function public.confirm_reception_kiosk_order(uuid,uuid,text,text,jsonb,bigint,text,text,text,text,boolean) to service_role;