-- Pay a service with UPI after the vendor completed it, and finish event
-- tickets by themselves when the UPI money is confirmed.
-- Run once on Neon (SQL Editor), after 2026-12-24_coupons.sql. Safe to run
-- again. Adds 3 columns, 1 index and 1 function, and credits the vendor when a
-- completed booking is paid. No existing data changes.

-- What a UPI payment is for, so the server can finish it by itself once the
-- money is confirmed: book the event ticket, or pay the completed service.
alter table public.app_payments add column if not exists intent        jsonb;
alter table public.app_payments add column if not exists intent_status text;   -- pending | running | done | failed | cancelled
alter table public.app_payments add column if not exists intent_result jsonb;  -- {"bookingId"} or {"error"}
create index if not exists app_payments_intent_idx on public.app_payments(intent_status)
  where intent_status in ('pending', 'running');

-- Pays a completed service from the wallet, once, in one locked step.
-- Errors: NOT_PAYABLE, INSUFFICIENT_BALANCE. Returns the new wallet balance.
create or replace function public.app_pay_booking(p_booking uuid, p_user uuid)
returns numeric
language plpgsql
as $$
declare
  b         public.app_bookings%rowtype;
  v_balance numeric;
begin
  select * into b from public.app_bookings where id = p_booking and user_id = p_user for update;
  if not found or b.kind <> 'service' or b.status <> 'completed'
     or b.payment_status <> 'pending' or b.total <= 0 then
    raise exception 'NOT_PAYABLE';
  end if;
  v_balance := public.app_apply_wallet_change(p_user, -b.total, 'debit', 'Payment for ' || b.reference, b.id);
  update public.app_bookings set payment_method = 'wallet', payment_status = 'paid' where id = b.id;
  return v_balance;
end;
$$;
revoke all on function public.app_pay_booking(uuid, uuid) from public;

-- Credit the vendor once a booking is both completed and paid.
create or replace function public.app_vendor_credit_sale()
returns trigger
language plpgsql
as $$
declare
  v_vendor  uuid;
  v_balance numeric;
  v_amount  numeric;
  v_coupon  numeric;
begin
  -- Completed AND paid. A service may be paid after it is completed.
  if new.status <> 'completed' or new.payment_status <> 'paid'
     or (old.status = 'completed' and old.payment_status = 'paid') then
    return new;
  end if;
  v_coupon := case when new.coupon_code is not null then new.discount else 0 end;
  v_amount := v_coupon + case when new.payment_method = 'wallet' and new.payment_status = 'paid' then new.total else 0 end;
  if v_amount <= 0 then
    return new;
  end if;
  if new.kind = 'shop_order' then
    select vendor_id into v_vendor from public.app_shops where id = new.shop_id;
  elsif new.kind = 'service' then
    select vendor_id into v_vendor from public.app_services where id = new.service_id;
  else
    select vendor_id into v_vendor from public.app_events where id = new.event_id;
  end if;
  if v_vendor is null then
    return new;
  end if;
  select wallet_balance into v_balance from public.app_vendors where id = v_vendor for update;
  if not found then
    return new;
  end if;
  if exists (select 1 from public.app_vendor_wallet_transactions where booking_id = new.id and type = 'sale') then
    return new;
  end if;
  update public.app_vendors set wallet_balance = v_balance + v_amount where id = v_vendor;
  insert into public.app_vendor_wallet_transactions (vendor_id, booking_id, type, amount, balance_after, description)
  values (v_vendor, new.id, 'sale', v_amount, v_balance + v_amount,
          case when v_amount = v_coupon then 'Coupon part of ' else 'Sale ' end || new.reference);
  return new;
end;
$$;
revoke all on function public.app_vendor_credit_sale() from public;
drop trigger if exists app_bookings_vendor_credit on public.app_bookings;
create trigger app_bookings_vendor_credit after update of status, payment_status on public.app_bookings
  for each row execute function public.app_vendor_credit_sale();
