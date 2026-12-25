-- ============================================================================
-- vendor_database.sql  (RUN SECOND, after main_database.sql)
-- Vendor accounts and profiles, business information, team members, vendor
-- wallet and payouts, multi-business owner links, orders/booking credit
-- triggers, ticket seat functions. Links to the customer tables with real
-- foreign keys (app_shops.vendor_id, app_services.vendor_id,
-- app_events.vendor_id, app_bookings...).
-- Same database as main_database.sql. Safe to run again.
-- ============================================================================

-- =====================================================================
--  Passwala Business (vendor app) — database schema
--
--  Same Supabase project as the Passwala customer app (the APK project).
--  Run the customer app's passwala/backend/database/schema.sql FIRST,
--  then this file: Supabase Dashboard → SQL Editor → New query → paste → Run.
--  Safe to run again: it only creates what is missing.
--
--  What it adds:
--    app_vendors            business accounts (owner, business, GST, licence)
--    app_vendor_sessions    one row per logged-in vendor device
--    app_vendor_otp_codes   WhatsApp OTPs for vendor login (hash only)
--    app_vendor_email_codes email codes for vendor email verification (hash only)
--    vendor_id column on app_shops, app_services, app_events: who owns it.
--  Shops, products, services and events a vendor adds go into the SAME
--  tables the customer app reads, so they show up there at once.
--
--  Security: RLS on, no policies, no rights for anon / authenticated.
--  Only the vendor server (service_role key) reads or writes these tables.
-- =====================================================================

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------
--  Vendor accounts
-- ---------------------------------------------------------------------
create table if not exists public.app_vendors (
  id                    uuid primary key default gen_random_uuid(),
  phone                 text not null unique,          -- 10 digit Indian mobile
  email                 text unique,                   -- lower-case
  full_name             text not null,
  business_name         text not null,
  vendor_type           text not null check (vendor_type in ('shop', 'service', 'event', 'rider')),
  gst_number            text check (gst_number ~ '^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$'),
  licence_number        text,
  aadhaar_last4         text check (aadhaar_last4 ~ '^[0-9]{4}$'),  -- only the last 4 digits are kept
  status                text not null default 'active' check (status in ('active', 'suspended')),
  email_verified_at     timestamptz,
  password_hash         text,
  password_failed       int not null default 0,
  password_locked_until timestamptz,
  last_login_at         timestamptz,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now()
);

-- Business address (added later; safe to run again).
-- Riders (vendor_type 'rider'): their vehicle and whether they take trips now.
alter table public.app_vendors drop constraint if exists app_vendors_vendor_type_check;
alter table public.app_vendors add constraint app_vendors_vendor_type_check
  check (vendor_type in ('shop', 'service', 'event', 'rider'));
alter table public.app_vendors add column if not exists vehicle_type text check (vehicle_type in ('bike', 'auto', 'car'));
alter table public.app_vendors add column if not exists vehicle_number text;
alter table public.app_vendors add column if not exists rider_online boolean not null default false;

-- Rider bank details (where Passwala sends the rider's money) and rider plans.
alter table public.app_vendors add column if not exists bank_holder text;
alter table public.app_vendors add column if not exists bank_name text;
alter table public.app_vendors add column if not exists bank_account_enc text;       -- encrypted when BANK_DATA_KEY is set
alter table public.app_vendors add column if not exists bank_account_last4 text;
alter table public.app_vendors add column if not exists bank_ifsc text;
alter table public.app_vendors add column if not exists bank_upi text;

-- Aadhaar verified from the UIDAI-signed QR on the card. Only the name on
-- the Aadhaar and a one-way fingerprint are kept (one Aadhaar, one account);
-- never the photo, address or date of birth.
alter table public.app_vendors add column if not exists aadhaar_verified_at timestamptz;
alter table public.app_vendors add column if not exists aadhaar_verified_name text;
alter table public.app_vendors add column if not exists aadhaar_ref_hash text;
create unique index if not exists app_vendors_aadhaar_ref_hash_key
  on public.app_vendors (aadhaar_ref_hash) where aadhaar_ref_hash is not null;

alter table public.app_vendors add column if not exists address_line text;
alter table public.app_vendors add column if not exists city text;
alter table public.app_vendors add column if not exists state text;
alter table public.app_vendors add column if not exists pincode text;

-- Approval (added later; safe to run again). A new account fills its whole
-- profile, submits it (submitted_at), and opens when an admin approves it or
-- by itself after 30 minutes (approved_by = 'auto').
alter table public.app_vendors add column if not exists photo_url text;
alter table public.app_vendors add column if not exists submitted_at timestamptz;
alter table public.app_vendors add column if not exists approved_at timestamptz;
alter table public.app_vendors add column if not exists approved_by text;
create index if not exists app_vendors_waiting on public.app_vendors (submitted_at) where approved_at is null;

create table if not exists public.app_vendor_sessions (
  id           uuid primary key default gen_random_uuid(),
  vendor_id    uuid not null references public.app_vendors(id) on delete cascade,
  device       text,
  created_at   timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  expires_at   timestamptz not null,
  revoked_at   timestamptz
);
create index if not exists app_vendor_sessions_vendor_idx on public.app_vendor_sessions(vendor_id);

-- Kept apart from the customer OTPs, so a person who is both a customer and
-- a vendor can log in to both apps without one code cancelling the other.
create table if not exists public.app_vendor_otp_codes (
  phone             text primary key,
  code_hash         text,
  expires_at        timestamptz not null default now(),
  attempts          int not null default 0,
  last_sent_at      timestamptz not null default now(),
  send_count        int not null default 0,
  window_started_at timestamptz not null default now(),
  locked_until      timestamptz
);

create table if not exists public.app_vendor_email_codes (
  vendor_id         uuid primary key references public.app_vendors(id) on delete cascade,
  email             text not null,
  code_hash         text,
  expires_at        timestamptz,
  attempts          int not null default 0,
  send_count        int not null default 0,
  window_started_at timestamptz not null default now(),
  last_sent_at      timestamptz
);

-- ---------------------------------------------------------------------
--  Who owns each listing (null = added by Passwala itself)
-- ---------------------------------------------------------------------
alter table public.app_shops    add column if not exists vendor_id uuid references public.app_vendors(id) on delete set null;
alter table public.app_services add column if not exists vendor_id uuid references public.app_vendors(id) on delete set null;
alter table public.app_events   add column if not exists vendor_id uuid references public.app_vendors(id) on delete set null;
create index if not exists app_shops_vendor_idx    on public.app_shops(vendor_id);
create index if not exists app_services_vendor_idx on public.app_services(vendor_id);
create index if not exists app_events_vendor_idx   on public.app_events(vendor_id);
create index if not exists app_bookings_shop_idx    on public.app_bookings(shop_id, created_at desc);
create index if not exists app_bookings_service_idx on public.app_bookings(service_id, created_at desc);
create index if not exists app_bookings_event_idx   on public.app_bookings(event_id, created_at desc);

-- updated_at trigger (function comes from the customer schema)
drop trigger if exists app_vendors_updated_at on public.app_vendors;
create trigger app_vendors_updated_at before update on public.app_vendors
  for each row execute function public.passwala_set_updated_at();

-- ---------------------------------------------------------------------
--  Atomic operations used by the vendor server
-- ---------------------------------------------------------------------

-- New WhatsApp OTP. Returns OK, LOCKED, WAIT or HOURLY_LIMIT.
create or replace function public.app_vendor_otp_issue(
  p_phone text, p_hash text, p_ttl_seconds int, p_resend_seconds int, p_max_per_hour int
)
returns text
language plpgsql
as $$
declare
  r public.app_vendor_otp_codes%rowtype;
begin
  insert into public.app_vendor_otp_codes (phone, last_sent_at, window_started_at)
  values (p_phone, now() - interval '1 day', now())
  on conflict (phone) do nothing;

  select * into r from public.app_vendor_otp_codes where phone = p_phone for update;
  if r.locked_until is not null and r.locked_until > now() then
    return 'LOCKED';
  end if;
  if r.last_sent_at > now() - make_interval(secs => p_resend_seconds) then
    return 'WAIT';
  end if;
  if r.window_started_at < now() - interval '1 hour' then
    r.send_count := 0;
    r.window_started_at := now();
  end if;
  if r.send_count >= p_max_per_hour then
    return 'HOURLY_LIMIT';
  end if;

  update public.app_vendor_otp_codes set
    code_hash = p_hash,
    expires_at = now() + make_interval(secs => p_ttl_seconds),
    attempts = 0,
    last_sent_at = now(),
    send_count = r.send_count + 1,
    window_started_at = r.window_started_at,
    locked_until = null
  where phone = p_phone;
  return 'OK';
end;
$$;

-- Check an OTP. Returns OK, NO_CODE, EXPIRED, WRONG or LOCKED.
create or replace function public.app_vendor_otp_check(
  p_phone text, p_hash text, p_max_attempts int, p_lock_minutes int
)
returns text
language plpgsql
as $$
declare
  r public.app_vendor_otp_codes%rowtype;
begin
  select * into r from public.app_vendor_otp_codes where phone = p_phone for update;
  if not found then
    return 'NO_CODE';
  end if;
  if r.locked_until is not null and r.locked_until > now() then
    return 'LOCKED';
  end if;
  if r.code_hash is null then
    return 'NO_CODE';
  end if;
  if r.expires_at < now() then
    update public.app_vendor_otp_codes set code_hash = null where phone = p_phone;
    return 'EXPIRED';
  end if;
  if r.code_hash = p_hash then
    update public.app_vendor_otp_codes set code_hash = null, attempts = 0 where phone = p_phone;
    return 'OK';
  end if;
  if r.attempts + 1 >= p_max_attempts then
    update public.app_vendor_otp_codes set code_hash = null, attempts = 0,
      locked_until = now() + make_interval(mins => p_lock_minutes)
    where phone = p_phone;
    return 'LOCKED';
  end if;
  update public.app_vendor_otp_codes set attempts = r.attempts + 1 where phone = p_phone;
  return 'WRONG';
end;
$$;

-- Count an email-login try. Returns OK, WRONG or LOCKED.
create or replace function public.app_vendor_password_attempt(
  p_vendor_id uuid, p_ok boolean, p_max_attempts int, p_lock_minutes int)
returns text
language plpgsql
as $$
declare
  v public.app_vendors%rowtype;
begin
  select * into v from public.app_vendors where id = p_vendor_id for update;
  if not found then
    return 'WRONG';
  end if;
  if v.password_locked_until is not null and v.password_locked_until > now() then
    return 'LOCKED';
  end if;
  if p_ok then
    update public.app_vendors
       set password_failed = 0, password_locked_until = null, last_login_at = now()
     where id = p_vendor_id;
    return 'OK';
  end if;
  if v.password_failed + 1 >= p_max_attempts then
    update public.app_vendors
       set password_failed = 0,
           password_locked_until = now() + make_interval(mins => p_lock_minutes)
     where id = p_vendor_id;
    return 'LOCKED';
  end if;
  update public.app_vendors set password_failed = v.password_failed + 1 where id = p_vendor_id;
  return 'WRONG';
end;
$$;

-- Store a new email code. Returns OK, WAIT or HOURLY_LIMIT.
create or replace function public.app_vendor_email_code_issue(
  p_vendor_id uuid, p_email text, p_hash text,
  p_ttl_seconds int, p_resend_seconds int, p_max_per_hour int)
returns text
language plpgsql
as $$
declare
  c public.app_vendor_email_codes%rowtype;
begin
  insert into public.app_vendor_email_codes (vendor_id, email) values (p_vendor_id, p_email)
  on conflict (vendor_id) do nothing;
  select * into c from public.app_vendor_email_codes where vendor_id = p_vendor_id for update;
  if c.last_sent_at is not null and c.last_sent_at > now() - make_interval(secs => p_resend_seconds) then
    return 'WAIT';
  end if;
  if c.window_started_at < now() - interval '1 hour' then
    c.send_count := 0;
    c.window_started_at := now();
  end if;
  if c.send_count >= p_max_per_hour then
    return 'HOURLY_LIMIT';
  end if;
  update public.app_vendor_email_codes set
    email = p_email, code_hash = p_hash, attempts = 0,
    expires_at = now() + make_interval(secs => p_ttl_seconds),
    send_count = c.send_count + 1, window_started_at = c.window_started_at,
    last_sent_at = now()
  where vendor_id = p_vendor_id;
  return 'OK';
end;
$$;

-- Check an email code; on OK the email is marked verified.
-- Returns OK, NO_CODE, EXPIRED, WRONG, TOO_MANY or EMAIL_CHANGED.
create or replace function public.app_vendor_email_code_check(
  p_vendor_id uuid, p_email text, p_hash text, p_max_attempts int)
returns text
language plpgsql
as $$
declare
  c public.app_vendor_email_codes%rowtype;
begin
  select * into c from public.app_vendor_email_codes where vendor_id = p_vendor_id for update;
  if not found or c.code_hash is null then
    return 'NO_CODE';
  end if;
  if c.email <> p_email then
    update public.app_vendor_email_codes set code_hash = null where vendor_id = p_vendor_id;
    return 'EMAIL_CHANGED';
  end if;
  if c.expires_at < now() then
    update public.app_vendor_email_codes set code_hash = null where vendor_id = p_vendor_id;
    return 'EXPIRED';
  end if;
  if c.code_hash <> p_hash then
    if c.attempts + 1 >= p_max_attempts then
      update public.app_vendor_email_codes set code_hash = null, attempts = 0 where vendor_id = p_vendor_id;
      return 'TOO_MANY';
    end if;
    update public.app_vendor_email_codes set attempts = c.attempts + 1 where vendor_id = p_vendor_id;
    return 'WRONG';
  end if;
  update public.app_vendor_email_codes set code_hash = null, attempts = 0 where vendor_id = p_vendor_id;
  update public.app_vendors set email_verified_at = now()
   where id = p_vendor_id and email = p_email;
  return 'OK';
end;
$$;

-- Change an event's seat count without losing sold seats.
-- Returns OK or SOLD_MORE (more seats already sold than the new total).
create or replace function public.app_vendor_set_event_seats(p_event_id uuid, p_total int)
returns text
language plpgsql
as $$
declare
  e public.app_events%rowtype;
  v_sold int;
begin
  select * into e from public.app_events where id = p_event_id for update;
  if not found then
    return 'NOT_FOUND';
  end if;
  v_sold := case when e.total_seats is null then 0
                 else greatest(e.total_seats - coalesce(e.available_seats, e.total_seats), 0) end;
  if p_total is null then
    update public.app_events set total_seats = null, available_seats = null where id = p_event_id;
    return 'OK';
  end if;
  if p_total < v_sold then
    return 'SOLD_MORE';
  end if;
  update public.app_events set total_seats = p_total, available_seats = p_total - v_sold where id = p_event_id;
  return 'OK';
end;
$$;

-- Only the server (service_role) may call these.
revoke all on function public.app_vendor_otp_issue(text, text, int, int, int) from public;
revoke all on function public.app_vendor_otp_check(text, text, int, int) from public;
revoke all on function public.app_vendor_password_attempt(uuid, boolean, int, int) from public;
revoke all on function public.app_vendor_email_code_issue(uuid, text, text, int, int, int) from public;
revoke all on function public.app_vendor_email_code_check(uuid, text, text, int) from public;
revoke all on function public.app_vendor_set_event_seats(uuid, int) from public;

-- ---------------------------------------------------------------------
--  Row Level Security: on, no policies, no rights for public roles.
-- ---------------------------------------------------------------------
do $$
declare t text;
begin
  foreach t in array array['app_vendors','app_vendor_sessions','app_vendor_otp_codes','app_vendor_email_codes']
  loop
    execute format('alter table public.%I enable row level security', t);
  end loop;
end $$;

-- Approval: accounts that already had shops, services or events keep working.
update public.app_vendors v set approved_at = now(), approved_by = 'existing', submitted_at = coalesce(v.submitted_at, now())
 where v.approved_at is null
   and (exists (select 1 from public.app_shops s where s.vendor_id = v.id)
     or exists (select 1 from public.app_services s where s.vendor_id = v.id)
     or exists (select 1 from public.app_events e where e.vendor_id = v.id));

-- Event entry: the QR code on a customer's ticket is scanned once at the gate
-- (vendor API POST /tickets/check-in). Safe to run again.
alter table public.app_bookings add column if not exists checked_in_at timestamptz;
alter table public.app_bookings add column if not exists checked_in_by uuid references public.app_vendors(id) on delete set null;

-- Vendor wallet + payouts (also in migrations/2026-12-19_vendor_wallet.sql)
-- Vendor earnings wallet + payouts (Passwala Pay, vendor side).
-- A wallet-paid order / booking / ticket is added to the vendor's balance when it
-- is marked completed (a database trigger, so vendor app, admin and any other
-- path all credit exactly once). The vendor asks to withdraw to their UPI ID;
-- an admin sends the money and marks it paid (or rejects, and the balance returns).
-- Run after the customer schema and vendor_schema.sql. Safe to run again.

alter table public.app_vendors add column if not exists wallet_balance numeric(12,2) not null default 0
  check (wallet_balance >= 0);

create table if not exists public.app_vendor_payouts (
  id            uuid primary key default gen_random_uuid(),
  reference     text not null unique,              -- e.g. PO-7K2Q9X
  vendor_id     uuid not null references public.app_vendors(id) on delete cascade,
  amount        numeric(12,2) not null check (amount > 0),
  upi_id        text not null,
  status        text not null default 'requested' check (status in ('requested', 'paid', 'rejected')),
  utr           text,
  note          text,
  created_at    timestamptz not null default now(),
  processed_at  timestamptz
);
create index if not exists app_vendor_payouts_vendor_idx on public.app_vendor_payouts(vendor_id, created_at desc);
create index if not exists app_vendor_payouts_open_idx on public.app_vendor_payouts(created_at) where status = 'requested';

create table if not exists public.app_vendor_wallet_transactions (
  id            uuid primary key default gen_random_uuid(),
  vendor_id     uuid not null references public.app_vendors(id) on delete cascade,
  booking_id    uuid references public.app_bookings(id) on delete set null,
  payout_id     uuid references public.app_vendor_payouts(id) on delete set null,
  type          text not null check (type in ('sale', 'payout', 'payout_reversed')),
  amount        numeric(12,2) not null check (amount > 0),
  balance_after numeric(12,2) not null,
  description   text,
  created_at    timestamptz not null default now()
);
create index if not exists app_vendor_wtx_vendor_idx on public.app_vendor_wallet_transactions(vendor_id, created_at desc);
-- One sale credit per booking, ever.
create unique index if not exists app_vendor_wtx_sale_once on public.app_vendor_wallet_transactions(booking_id)
  where type = 'sale';

-- Credit the vendor when a booking is completed: money paid with Passwala Pay,
-- plus the coupon part (Passwala pays it, also when the rest was cash).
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

drop trigger if exists app_bookings_vendor_credit on public.app_bookings;
create trigger app_bookings_vendor_credit after update of status, payment_status on public.app_bookings
  for each row execute function public.app_vendor_credit_sale();

-- Vendor asks to withdraw: the amount leaves the balance at once (so it cannot be
-- spent twice). Errors: INVALID_AMOUNT, BELOW_MINIMUM, INSUFFICIENT_BALANCE,
-- TOO_MANY_OPEN, VENDOR_NOT_FOUND. Returns the new payout id.
create or replace function public.app_vendor_request_payout(
  p_vendor uuid, p_amount numeric, p_upi text, p_reference text, p_min numeric default 100
)
returns uuid
language plpgsql
as $$
declare
  v_balance numeric;
  v_open    int;
  v_id      uuid;
begin
  if p_amount is null or p_amount <= 0 then raise exception 'INVALID_AMOUNT'; end if;
  if p_amount < p_min then raise exception 'BELOW_MINIMUM'; end if;
  select wallet_balance into v_balance from public.app_vendors where id = p_vendor for update;
  if not found then raise exception 'VENDOR_NOT_FOUND'; end if;
  if v_balance < p_amount then raise exception 'INSUFFICIENT_BALANCE'; end if;
  select count(*) into v_open from public.app_vendor_payouts where vendor_id = p_vendor and status = 'requested';
  if v_open >= 3 then raise exception 'TOO_MANY_OPEN'; end if;
  update public.app_vendors set wallet_balance = v_balance - p_amount where id = p_vendor;
  insert into public.app_vendor_payouts (reference, vendor_id, amount, upi_id)
  values (p_reference, p_vendor, p_amount, p_upi) returning id into v_id;
  insert into public.app_vendor_wallet_transactions (vendor_id, payout_id, type, amount, balance_after, description)
  values (p_vendor, v_id, 'payout', p_amount, v_balance - p_amount, 'Withdrawal ' || p_reference || ' to ' || p_upi);
  return v_id;
end;
$$;

-- Admin settles a withdrawal. 'paid' keeps the money gone; 'rejected' puts it back.
-- Only a 'requested' payout can be settled, once. Errors: PAYOUT_NOT_FOUND, ALREADY_DONE.
create or replace function public.app_vendor_resolve_payout(
  p_payout uuid, p_status text, p_utr text default null, p_note text default null
)
returns text
language plpgsql
as $$
declare
  v_p       public.app_vendor_payouts%rowtype;
  v_balance numeric;
begin
  if p_status not in ('paid', 'rejected') then raise exception 'INVALID_STATUS'; end if;
  select * into v_p from public.app_vendor_payouts where id = p_payout for update;
  if not found then raise exception 'PAYOUT_NOT_FOUND'; end if;
  if v_p.status <> 'requested' then raise exception 'ALREADY_DONE'; end if;
  update public.app_vendor_payouts
     set status = p_status, utr = p_utr, note = p_note, processed_at = now() where id = p_payout;
  if p_status = 'rejected' then
    select wallet_balance into v_balance from public.app_vendors where id = v_p.vendor_id for update;
    update public.app_vendors set wallet_balance = v_balance + v_p.amount where id = v_p.vendor_id;
    insert into public.app_vendor_wallet_transactions (vendor_id, payout_id, type, amount, balance_after, description)
    values (v_p.vendor_id, v_p.id, 'payout_reversed', v_p.amount, v_balance + v_p.amount,
            'Withdrawal ' || v_p.reference || ' returned' || coalesce(' – ' || p_note, ''));
  end if;
  return p_status;
end;
$$;

revoke all on function public.app_vendor_credit_sale() from public;
revoke all on function public.app_vendor_request_payout(uuid, numeric, text, text, numeric) from public;
revoke all on function public.app_vendor_resolve_payout(uuid, text, text, text) from public;

do $$
declare t text;
begin
  foreach t in array array['app_vendor_payouts', 'app_vendor_wallet_transactions']
  loop
    execute format('alter table public.%I enable row level security', t);
  end loop;
end $$;


-- Several businesses per login (also in migrations/2026-12-19_multi_business.sql)
-- More than one business under one login (for example an event account and a shop).
-- The first business is the owner's login account (owner_id is null). Each extra
-- business is its own app_vendors row (own shop / services / events, own admin
-- approval, auto-approved after the waiting time) that points to the owner.
-- The mobile number and email stay unique among OWNER accounts only.
-- Safe to run again.
alter table public.app_vendors add column if not exists owner_id uuid references public.app_vendors(id) on delete cascade;
create index if not exists app_vendors_owner_idx on public.app_vendors(owner_id) where owner_id is not null;

do $$
declare c record;
begin
  for c in
    select con.conname
      from pg_constraint con
      join pg_attribute a on a.attrelid = con.conrelid and a.attnum = any (con.conkey)
     where con.conrelid = 'public.app_vendors'::regclass and con.contype = 'u'
       and a.attname in ('phone', 'email') and array_length(con.conkey, 1) = 1
  loop
    execute format('alter table public.app_vendors drop constraint %I', c.conname);
  end loop;
end $$;

create unique index if not exists app_vendors_phone_owner_uq on public.app_vendors(phone) where owner_id is null;
create unique index if not exists app_vendors_email_owner_uq on public.app_vendors(email) where owner_id is null and email is not null;


-- ===== 2026-12-16_single_device.sql =====
-- One phone per business account at a time.
-- Run once in the Supabase SQL editor (existing sessions keep device_id = null
-- and do not block logins until they expire or log out).
alter table public.app_vendor_sessions add column if not exists device_id text;
create index if not exists app_vendor_sessions_vendor_device_idx
  on public.app_vendor_sessions(vendor_id, device_id) where revoked_at is null;


-- ===== 2026-12-18_team_members.sql =====
-- Team members (staff) of a business account.
-- Run once in the Supabase SQL editor.
-- Only the vendor server (service key) reads or writes this table.
create table if not exists public.app_team_members (
  id          uuid primary key default gen_random_uuid(),
  vendor_id   uuid not null references public.app_vendors(id) on delete cascade,
  name        text not null,
  email       text,
  phone       text,
  role        text not null,
  permissions text[] not null default '{}',
  status      text not null default 'active',
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create index if not exists app_team_members_vendor_idx on public.app_team_members(vendor_id, created_at);
alter table public.app_team_members enable row level security;


-- ===== 2026-12-19_media.sql =====
-- Photos uploaded by vendors, kept in PostgreSQL itself (used when the backend
-- runs with DATABASE_URL instead of Supabase Storage). Served by the vendor
-- API at GET /api/vendor/media/:id.
create table if not exists public.app_media (
  id           uuid primary key default gen_random_uuid(),
  vendor_id    uuid not null references public.app_vendors(id) on delete cascade,
  content_type text not null check (content_type in ('image/jpeg', 'image/png', 'image/webp')),
  data         bytea not null check (octet_length(data) <= 2097152),
  created_at   timestamptz not null default now()
);
create index if not exists app_media_vendor_idx on public.app_media (vendor_id);
alter table public.app_media enable row level security;


-- ===== 2026-12-19_multi_business.sql =====
-- More than one business under one login (for example an event account and a shop).
-- The first business is the owner's login account (owner_id is null). Each extra
-- business is its own app_vendors row (own shop / services / events, own admin
-- approval, auto-approved after the waiting time) that points to the owner.
-- The mobile number and email stay unique among OWNER accounts only.
-- Safe to run again.
alter table public.app_vendors add column if not exists owner_id uuid references public.app_vendors(id) on delete cascade;
create index if not exists app_vendors_owner_idx on public.app_vendors(owner_id) where owner_id is not null;

do $$
declare c record;
begin
  for c in
    select con.conname
      from pg_constraint con
      join pg_attribute a on a.attrelid = con.conrelid and a.attnum = any (con.conkey)
     where con.conrelid = 'public.app_vendors'::regclass and con.contype = 'u'
       and a.attname in ('phone', 'email') and array_length(con.conkey, 1) = 1
  loop
    execute format('alter table public.app_vendors drop constraint %I', c.conname);
  end loop;
end $$;

create unique index if not exists app_vendors_phone_owner_uq on public.app_vendors(phone) where owner_id is null;
create unique index if not exists app_vendors_email_owner_uq on public.app_vendors(email) where owner_id is null and email is not null;


-- ===== 2026-12-19_vendor_wallet.sql =====
-- Vendor earnings wallet + payouts (Passwala Pay, vendor side).
-- A wallet-paid order / booking / ticket is added to the vendor's balance when it
-- is marked completed (a database trigger, so vendor app, admin and any other
-- path all credit exactly once). The vendor asks to withdraw to their UPI ID;
-- an admin sends the money and marks it paid (or rejects, and the balance returns).
-- Run after the customer schema and vendor_schema.sql. Safe to run again.

alter table public.app_vendors add column if not exists wallet_balance numeric(12,2) not null default 0
  check (wallet_balance >= 0);

create table if not exists public.app_vendor_payouts (
  id            uuid primary key default gen_random_uuid(),
  reference     text not null unique,              -- e.g. PO-7K2Q9X
  vendor_id     uuid not null references public.app_vendors(id) on delete cascade,
  amount        numeric(12,2) not null check (amount > 0),
  upi_id        text not null,
  status        text not null default 'requested' check (status in ('requested', 'paid', 'rejected')),
  utr           text,
  note          text,
  created_at    timestamptz not null default now(),
  processed_at  timestamptz
);
create index if not exists app_vendor_payouts_vendor_idx on public.app_vendor_payouts(vendor_id, created_at desc);
create index if not exists app_vendor_payouts_open_idx on public.app_vendor_payouts(created_at) where status = 'requested';

create table if not exists public.app_vendor_wallet_transactions (
  id            uuid primary key default gen_random_uuid(),
  vendor_id     uuid not null references public.app_vendors(id) on delete cascade,
  booking_id    uuid references public.app_bookings(id) on delete set null,
  payout_id     uuid references public.app_vendor_payouts(id) on delete set null,
  type          text not null check (type in ('sale', 'payout', 'payout_reversed')),
  amount        numeric(12,2) not null check (amount > 0),
  balance_after numeric(12,2) not null,
  description   text,
  created_at    timestamptz not null default now()
);
create index if not exists app_vendor_wtx_vendor_idx on public.app_vendor_wallet_transactions(vendor_id, created_at desc);
-- One sale credit per booking, ever.
create unique index if not exists app_vendor_wtx_sale_once on public.app_vendor_wallet_transactions(booking_id)
  where type = 'sale';

-- Credit the vendor when a booking is completed: money paid with Passwala Pay,
-- plus the coupon part (Passwala pays it, also when the rest was cash).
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

drop trigger if exists app_bookings_vendor_credit on public.app_bookings;
create trigger app_bookings_vendor_credit after update of status, payment_status on public.app_bookings
  for each row execute function public.app_vendor_credit_sale();

-- Vendor asks to withdraw: the amount leaves the balance at once (so it cannot be
-- spent twice). Errors: INVALID_AMOUNT, BELOW_MINIMUM, INSUFFICIENT_BALANCE,
-- TOO_MANY_OPEN, VENDOR_NOT_FOUND. Returns the new payout id.
create or replace function public.app_vendor_request_payout(
  p_vendor uuid, p_amount numeric, p_upi text, p_reference text, p_min numeric default 100
)
returns uuid
language plpgsql
as $$
declare
  v_balance numeric;
  v_open    int;
  v_id      uuid;
begin
  if p_amount is null or p_amount <= 0 then raise exception 'INVALID_AMOUNT'; end if;
  if p_amount < p_min then raise exception 'BELOW_MINIMUM'; end if;
  select wallet_balance into v_balance from public.app_vendors where id = p_vendor for update;
  if not found then raise exception 'VENDOR_NOT_FOUND'; end if;
  if v_balance < p_amount then raise exception 'INSUFFICIENT_BALANCE'; end if;
  select count(*) into v_open from public.app_vendor_payouts where vendor_id = p_vendor and status = 'requested';
  if v_open >= 3 then raise exception 'TOO_MANY_OPEN'; end if;
  update public.app_vendors set wallet_balance = v_balance - p_amount where id = p_vendor;
  insert into public.app_vendor_payouts (reference, vendor_id, amount, upi_id)
  values (p_reference, p_vendor, p_amount, p_upi) returning id into v_id;
  insert into public.app_vendor_wallet_transactions (vendor_id, payout_id, type, amount, balance_after, description)
  values (p_vendor, v_id, 'payout', p_amount, v_balance - p_amount, 'Withdrawal ' || p_reference || ' to ' || p_upi);
  return v_id;
end;
$$;

-- Admin settles a withdrawal. 'paid' keeps the money gone; 'rejected' puts it back.
-- Only a 'requested' payout can be settled, once. Errors: PAYOUT_NOT_FOUND, ALREADY_DONE.
create or replace function public.app_vendor_resolve_payout(
  p_payout uuid, p_status text, p_utr text default null, p_note text default null
)
returns text
language plpgsql
as $$
declare
  v_p       public.app_vendor_payouts%rowtype;
  v_balance numeric;
begin
  if p_status not in ('paid', 'rejected') then raise exception 'INVALID_STATUS'; end if;
  select * into v_p from public.app_vendor_payouts where id = p_payout for update;
  if not found then raise exception 'PAYOUT_NOT_FOUND'; end if;
  if v_p.status <> 'requested' then raise exception 'ALREADY_DONE'; end if;
  update public.app_vendor_payouts
     set status = p_status, utr = p_utr, note = p_note, processed_at = now() where id = p_payout;
  if p_status = 'rejected' then
    select wallet_balance into v_balance from public.app_vendors where id = v_p.vendor_id for update;
    update public.app_vendors set wallet_balance = v_balance + v_p.amount where id = v_p.vendor_id;
    insert into public.app_vendor_wallet_transactions (vendor_id, payout_id, type, amount, balance_after, description)
    values (v_p.vendor_id, v_p.id, 'payout_reversed', v_p.amount, v_balance + v_p.amount,
            'Withdrawal ' || v_p.reference || ' returned' || coalesce(' – ' || p_note, ''));
  end if;
  return p_status;
end;
$$;

revoke all on function public.app_vendor_credit_sale() from public;
revoke all on function public.app_vendor_request_payout(uuid, numeric, text, text, numeric) from public;
revoke all on function public.app_vendor_resolve_payout(uuid, text, text, text) from public;

do $$
declare t text;
begin
  foreach t in array array['app_vendor_payouts', 'app_vendor_wallet_transactions']
  loop
    execute format('alter table public.%I enable row level security', t);
  end loop;
end $$;


-- ---------------------------------------------------------------------
--  Rider plans (4 to 5 plans, edited in the admin panel) and the plan each
--  rider asked for. A rider pays Passwala outside the app (UPI), then the
--  admin activates the plan.
-- ---------------------------------------------------------------------
create table if not exists public.app_rider_plans (
  id                 uuid primary key default gen_random_uuid(),
  name               text not null unique,
  description        text,
  price              numeric(10,2) not null default 0 check (price >= 0),
  duration_days      int not null default 1 check (duration_days > 0),
  commission_percent numeric(5,2) not null default 0 check (commission_percent between 0 and 100),
  perks              jsonb not null default '[]',
  sort_order         int not null default 0,
  is_active          boolean not null default true,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now()
);

create table if not exists public.app_rider_subscriptions (
  id            uuid primary key default gen_random_uuid(),
  rider_id      uuid not null references public.app_vendors(id) on delete cascade,
  plan_id       uuid not null references public.app_rider_plans(id) on delete restrict,
  status        text not null default 'requested' check (status in ('requested', 'active', 'expired', 'rejected')),
  utr           text,                       -- payment reference the rider typed (optional)
  note          text,
  requested_at  timestamptz not null default now(),
  activated_at  timestamptz,
  expires_at    timestamptz
);
create index if not exists app_rider_subs_rider on public.app_rider_subscriptions (rider_id, requested_at desc);
create index if not exists app_rider_subs_waiting on public.app_rider_subscriptions (requested_at) where status = 'requested';
-- Passwala's share of every finished ride. It is worked out when the rider
-- completes the ride (the percent of the plan the rider has at that time) and
-- the rider pays it to Passwala at the end of the day. The admin records each
-- payment below; what the rider still owes = shares - payments.
alter table public.app_rides add column if not exists commission_percent numeric(5,2);
alter table public.app_rides add column if not exists commission_amount numeric(10,2);
create table if not exists public.app_rider_due_payments (
  id          uuid primary key default gen_random_uuid(),
  rider_id    uuid not null references public.app_vendors(id) on delete cascade,
  amount      numeric(10,2) not null check (amount > 0),
  note        text,
  recorded_by uuid,                         -- admin id (no foreign key: other file)
  created_at  timestamptz not null default now()
);
create index if not exists app_rider_due_payments_rider on public.app_rider_due_payments (rider_id, created_at desc);
alter table public.app_rider_due_payments enable row level security;

alter table public.app_rider_plans enable row level security;
alter table public.app_rider_subscriptions enable row level security;

insert into public.app_rider_plans (name, description, price, duration_days, commission_percent, perks, sort_order) values
  ('Pay per ride',  'No joining fee. Passwala keeps a share of every ride.',        0,    1,  20, '["No joining fee","Start any time"]', 1),
  ('Daily Pass',    'One day of rides with a lower Passwala share.',                49,   1,  10, '["Valid for 1 day","Lower Passwala share"]', 2),
  ('Weekly Pass',   'A full week of rides. Best for part-time riders.',             249,  7,  8,  '["Valid for 7 days","Lower Passwala share","Priority support"]', 3),
  ('Monthly Pass',  'A month of rides. Best for full-time riders.',                 799,  30, 5,  '["Valid for 30 days","Lowest Passwala share","Priority support"]', 4),
  ('Quarterly Pro', 'Three months, zero Passwala share on every ride.',             1999, 90, 0,  '["Valid for 90 days","Zero Passwala share","Priority support","Pro badge"]', 5)
on conflict (name) do nothing;

-- Deleting a business account keeps it for 24 hours (the owner can recover it),
-- then the server erases it. deleted_hidden: the listings that were open, so
-- recovering opens exactly those again.
alter table public.app_vendors add column if not exists deleted_at timestamptz;
alter table public.app_vendors add column if not exists deleted_hidden jsonb;
create index if not exists app_vendors_deleted_idx on public.app_vendors(deleted_at) where deleted_at is not null;
