-- This SECURITY DEFINER helper runs through its table trigger; API roles do
-- not need direct EXECUTE permission to insert or update a qualifying visit.
revoke all on function public.enforce_one_open_kiosk_order_per_phone()
  from public, anon, authenticated;
