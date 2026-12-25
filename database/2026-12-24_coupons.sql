-- Coupon codes (admin panel -> Coupons; customer app -> checkout, service, ticket).
-- Run once on Neon (SQL Editor). Safe to run again. Adds 1 table, 2 columns and
-- 2 functions, and lets a vendor get the full price of a booking paid with a coupon
-- (Passwala pays the coupon part). No existing data changes.
-- Run main_database.sql and vendor_database.sql first.

create table if not exists public.app_coupons (
  id             uuid primary key default gen_random_uuid(),
  code           text not null unique check (code ~ '^[A-Z0-9]{4,20}$'),
  description    text not null default '',
  discount_type  text not null check (discount_type in ('flat', 'percent')),
  value          numeric(10,2) not null check (value > 0),
  max_discount   numeric(10,2) check (max_discount > 0),       -- cap for percent codes
  min_order      numeric(10,2) not null default 0 check (min_order >= 0),
  applies_to     text not null default 'all' check (applies_to in ('all', 'shop_order', 'service', 'event')),
  total_limit    int check (total_limit > 0),                  -- null = no limit
  per_user_limit int not null default 1 check (per_user_limit > 0),
  show_in_app    boolean not null default true,                -- false = only people who know the code
  starts_at      timestamptz not null default now(),
  ends_at        timestamptz,
  is_active      boolean not null default true,
  created_at     timestamptz not null default now(),
  constraint app_coupons_percent check (discount_type <> 'percent' or value <= 100),
  constraint app_coupons_dates check (ends_at is null or ends_at > starts_at)
);
alter table public.app_coupons enable row level security;

alter table public.app_bookings add column if not exists coupon_id   uuid references public.app_coupons(id) on delete set null;
alter table public.app_bookings add column if not exists coupon_code text;
create index if not exists app_bookings_coupon_idx on public.app_bookings(coupon_id) where coupon_id is not null;

-- How much a code takes off. Raises COUPON:<message for the customer>.
-- Cancelled bookings give the use back.
create or replace function public.app_coupon_discount(p_code text, p_user uuid, p_kind text, p_amount numeric)
returns numeric
language plpgsql
as $$
declare
  c      public.app_coupons%rowtype;
  v_used int;
  v_mine int;
  v_off  numeric;
begin
  select * into c from public.app_coupons where code = upper(trim(p_code));
  if not found or not c.is_active then raise exception 'COUPON:This coupon code is not valid.'; end if;
  if c.starts_at > now() then raise exception 'COUPON:This coupon has not started yet.'; end if;
  if c.ends_at is not null and c.ends_at <= now() then raise exception 'COUPON:This coupon has expired.'; end if;
  if c.applies_to <> 'all' and c.applies_to <> p_kind then
    raise exception 'COUPON:This coupon is only for %.',
      case c.applies_to when 'shop_order' then 'shop orders' when 'service' then 'services' else 'event tickets' end;
  end if;
  if p_amount < c.min_order then
    raise exception 'COUPON:This coupon needs an order of at least ₹%.', trim(trailing '.' from trim(trailing '0' from c.min_order::text));
  end if;
  select count(*), count(*) filter (where user_id = p_user) into v_used, v_mine
    from public.app_bookings where coupon_id = c.id and status <> 'cancelled';
  if v_mine >= c.per_user_limit then raise exception 'COUPON:You have already used this coupon.'; end if;
  if c.total_limit is not null and v_used >= c.total_limit then raise exception 'COUPON:This coupon is fully used.'; end if;
  v_off := case c.discount_type when 'flat' then c.value else round(p_amount * c.value / 100, 2) end;
  if c.max_discount is not null then v_off := least(v_off, c.max_discount); end if;
  return least(v_off, p_amount);
end;
$$;

-- Puts the code on a new booking and lowers its total, in one step. The coupon
-- row is locked, so two people can never take the last use.
create or replace function public.app_apply_coupon(p_booking uuid, p_code text)
returns numeric
language plpgsql
as $$
declare
  b     public.app_bookings%rowtype;
  v_id  uuid;
  v_off numeric;
begin
  select id into v_id from public.app_coupons where code = upper(trim(p_code)) for update;
  select * into b from public.app_bookings where id = p_booking for update;
  if not found or b.coupon_id is not null or b.payment_status <> 'pending' then
    raise exception 'COUPON:This coupon cannot be used on this booking.';
  end if;
  v_off := public.app_coupon_discount(p_code, b.user_id, b.kind, b.subtotal);
  update public.app_bookings
     set coupon_id = v_id, coupon_code = upper(trim(p_code)), discount = v_off, total = b.total - v_off,
         payment_status = case when b.total - v_off <= 0 then 'paid' else payment_status end
   where id = b.id;
  return v_off;
end;
$$;
revoke all on function public.app_coupon_discount(text, uuid, text, numeric) from public;
revoke all on function public.app_apply_coupon(uuid, text) from public;

-- Credit the vendor when a booking is completed: the money paid with Passwala
-- Pay, plus the coupon part (Passwala pays it, also when the rest was cash).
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
