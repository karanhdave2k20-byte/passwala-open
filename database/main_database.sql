-- ============================================================================
-- main_database.sql  (RUN FIRST)
-- Customer side of the ONE Passwala PostgreSQL database, plus the tables that
-- both apps share: users, categories, shops, services, events, bookings,
-- wallet, payments, notifications, reviews, settings...
--
-- One database, three files, this order:
--   1. main_database.sql    customers + shared tables
--   2. vendor_database.sql  vendors, their business data (adds vendor_id
--                           columns to shops / services / events / bookings)
--   3. admin_database.sql   admin accounts, sessions, audit log, settings
-- Every file is safe to run again (create ... if not exists).
-- Works on plain PostgreSQL 14+ and on Supabase's Postgres.
-- ============================================================================

-- =====================================================================
--  Passwala App (Android APK) — database schema
--
--  For the APK's OWN Supabase project (not the web app's project).
--  How to run: Supabase Dashboard → SQL Editor → New query → paste this
--  whole file → Run. Safe to run again: it only creates what is missing.
--
--  Every table and function name starts with "app_", so this can sit in a
--  project that already has other tables (users, shops, ...) without
--  touching them.
--
--  Security: Row Level Security is ON for every table and no policies are
--  added, so the public anon key cannot read or write anything. Only the
--  Passwala server (service_role key) talks to these tables.
-- =====================================================================

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------
--  Helpers
-- ---------------------------------------------------------------------
create or replace function public.passwala_set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------
--  Users & login
-- ---------------------------------------------------------------------
create table if not exists public.app_users (
  id             uuid primary key default gen_random_uuid(),
  phone          text unique,                 -- 10 digit Indian number
  email          text unique,                 -- stored lower-case
  full_name      text,
  avatar_url     text,
  wallet_balance numeric(12,2) not null default 0 check (wallet_balance >= 0),
  is_active      boolean not null default true,
  last_login_at  timestamptz,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  constraint users_has_contact check (phone is not null or email is not null)
);

-- Email + password login (password is set in the app after an OTP login).
-- Only a scrypt hash is kept. 5 wrong tries lock email login for 30 minutes.
alter table public.app_users add column if not exists password_hash text;
alter table public.app_users add column if not exists password_failed int not null default 0;
alter table public.app_users add column if not exists password_locked_until timestamptz;

-- Email verification: a 6 digit code is mailed; only its hash is kept.
alter table public.app_users add column if not exists email_verified_at timestamptz;
create table if not exists public.app_email_codes (
  user_id           uuid primary key references public.app_users(id) on delete cascade,
  email             text not null,
  code_hash         text,
  expires_at        timestamptz,
  attempts          int not null default 0,
  send_count        int not null default 0,
  window_started_at timestamptz not null default now(),
  last_sent_at      timestamptz
);

-- One OTP row per phone. The code itself is never stored, only its hash.
-- The row also keeps the send / wrong-attempt counters used for rate limits.
create table if not exists public.app_otp_codes (
  phone             text primary key,
  code_hash         text,
  expires_at        timestamptz not null default now(),
  attempts          int not null default 0,
  last_sent_at      timestamptz not null default now(),
  send_count        int not null default 0,
  window_started_at timestamptz not null default now(),
  locked_until      timestamptz
);
-- upgrades for databases created from an older version of this file
alter table public.app_otp_codes alter column code_hash drop not null;
alter table public.app_otp_codes add column if not exists send_count int not null default 0;
alter table public.app_otp_codes add column if not exists window_started_at timestamptz not null default now();
alter table public.app_otp_codes add column if not exists locked_until timestamptz;

-- One row per logged-in device. Logging out revokes the row, so a stolen or
-- old token stops working at once.
create table if not exists public.app_sessions (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references public.app_users(id) on delete cascade,
  device       text,
  device_id    text,                        -- app install id; one phone per account
  created_at   timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  expires_at   timestamptz not null,
  revoked_at   timestamptz
);
create index if not exists app_sessions_user_idx on public.app_sessions(user_id);

create table if not exists public.app_addresses (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references public.app_users(id) on delete cascade,
  label         text not null default 'Home' check (label in ('Home', 'Work', 'Other')),
  full_name     text,
  mobile_number text,
  house_flat    text,
  street_area   text,
  full_address  text not null,
  landmark      text,
  city          text,
  state         text,
  postal_code   text,
  latitude      double precision,
  longitude     double precision,
  is_default    boolean not null default false,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
create index if not exists app_addresses_user_idx on public.app_addresses(user_id);
-- at most one default address per user
create unique index if not exists app_addresses_one_default
  on public.app_addresses(user_id) where is_default;

-- ---------------------------------------------------------------------
--  Catalog: shops, products, services, events
-- ---------------------------------------------------------------------
create table if not exists public.app_categories (
  id         uuid primary key default gen_random_uuid(),
  kind       text not null check (kind in ('shop', 'service', 'event')),
  name       text not null,
  icon       text,                 -- Material icon name used by the app
  sort_order int not null default 0,
  is_active  boolean not null default true,
  unique (kind, name)
);

create table if not exists public.app_shops (
  id           uuid primary key default gen_random_uuid(),
  category_id  uuid references public.app_categories(id) on delete set null,
  name         text not null,
  description  text,
  phone        text,
  address      text,
  city         text,
  latitude     double precision,
  longitude    double precision,
  image_url    text,
  opens_at     time,
  closes_at    time,
  delivery_fee numeric(10,2) not null default 0 check (delivery_fee >= 0),
  rating       numeric(2,1) not null default 0 check (rating between 0 and 5),
  rating_count int not null default 0,
  is_active    boolean not null default true,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);
create index if not exists app_shops_category_idx on public.app_shops(category_id);
create index if not exists app_shops_city_idx on public.app_shops(city);

create table if not exists public.app_products (
  id          uuid primary key default gen_random_uuid(),
  shop_id     uuid not null references public.app_shops(id) on delete cascade,
  name        text not null,
  description text,
  unit        text,                 -- e.g. '1 kg', '500 ml'
  price       numeric(10,2) not null check (price >= 0),
  mrp         numeric(10,2) check (mrp >= 0),
  image_url   text,
  in_stock    boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create index if not exists app_products_shop_idx on public.app_products(shop_id);

create table if not exists public.app_services (
  id            uuid primary key default gen_random_uuid(),
  category_id   uuid references public.app_categories(id) on delete set null,
  name          text not null,
  description   text,
  provider_name text,
  provider_phone text,
  base_price    numeric(10,2) not null check (base_price >= 0),
  duration_min  int,
  city          text,
  image_url     text,
  rating        numeric(2,1) not null default 0 check (rating between 0 and 5),
  rating_count  int not null default 0,
  is_active     boolean not null default true,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
create index if not exists app_services_category_idx on public.app_services(category_id);

create table if not exists public.app_events (
  id                uuid primary key default gen_random_uuid(),
  category_id       uuid references public.app_categories(id) on delete set null,
  title             text not null,
  description       text,
  cover_image_url   text,
  venue             text,
  city              text,
  starts_at         timestamptz not null,
  ends_at           timestamptz,
  organizer_name    text,
  organizer_contact text,
  price             numeric(10,2) not null default 0 check (price >= 0),
  currency          text not null default 'INR',
  total_seats       int check (total_seats >= 0),   -- null = unlimited
  available_seats   int check (available_seats >= 0),
  tags              text[] not null default '{}',
  is_active         boolean not null default true,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);
create index if not exists app_events_category_idx on public.app_events(category_id);
create index if not exists app_events_starts_idx on public.app_events(starts_at);

-- ---------------------------------------------------------------------
--  Bookings (shop orders, service appointments, event tickets)
-- ---------------------------------------------------------------------
create table if not exists public.app_bookings (
  id               uuid primary key default gen_random_uuid(),
  reference        text not null unique,          -- shown to the user, e.g. PW-7K2Q9X
  user_id          uuid not null references public.app_users(id) on delete cascade,
  kind             text not null check (kind in ('shop_order', 'service', 'event')),
  status           text not null default 'confirmed'
                   check (status in ('pending', 'confirmed', 'in_progress', 'completed', 'cancelled')),
  shop_id          uuid references public.app_shops(id) on delete set null,
  service_id       uuid references public.app_services(id) on delete set null,
  event_id         uuid references public.app_events(id) on delete set null,
  address_id       uuid references public.app_addresses(id) on delete set null,
  quantity         int not null default 1 check (quantity > 0),
  scheduled_at     timestamptz,
  notes            text,
  subtotal         numeric(12,2) not null default 0,
  delivery_fee     numeric(12,2) not null default 0,
  discount         numeric(12,2) not null default 0,
  total            numeric(12,2) not null default 0 check (total >= 0),
  payment_method   text not null default 'cash' check (payment_method in ('cash', 'wallet')),
  payment_status   text not null default 'pending'
                   check (payment_status in ('pending', 'paid', 'refunded')),
  cancelled_at     timestamptz,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  constraint bookings_target check (
    (kind = 'shop_order' and shop_id is not null) or
    (kind = 'service'    and service_id is not null) or
    (kind = 'event'      and event_id is not null)
  )
);
create index if not exists app_bookings_user_idx on public.app_bookings(user_id, created_at desc);

create table if not exists public.app_booking_items (
  id           uuid primary key default gen_random_uuid(),
  booking_id   uuid not null references public.app_bookings(id) on delete cascade,
  product_id   uuid references public.app_products(id) on delete set null,
  product_name text not null,          -- copied so old orders stay readable
  unit_price   numeric(10,2) not null,
  quantity     int not null check (quantity > 0),
  line_total   numeric(12,2) not null
);
create index if not exists app_booking_items_booking_idx on public.app_booking_items(booking_id);

-- ---------------------------------------------------------------------
--  Wallet, saved items, reviews, notifications, support
-- ---------------------------------------------------------------------
create table if not exists public.app_wallet_transactions (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references public.app_users(id) on delete cascade,
  booking_id    uuid references public.app_bookings(id) on delete set null,
  type          text not null check (type in ('credit', 'debit', 'refund')),
  amount        numeric(12,2) not null check (amount > 0),
  balance_after numeric(12,2) not null,
  description   text,
  created_at    timestamptz not null default now()
);
create index if not exists app_wallet_tx_user_idx on public.app_wallet_transactions(user_id, created_at desc);

create table if not exists public.app_saved_items (
  user_id    uuid not null references public.app_users(id) on delete cascade,
  item_type  text not null check (item_type in ('shop', 'product', 'service', 'event')),
  item_id    uuid not null,
  created_at timestamptz not null default now(),
  primary key (user_id, item_type, item_id)
);

create table if not exists public.app_reviews (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.app_users(id) on delete cascade,
  target_type text not null check (target_type in ('shop', 'product', 'service', 'event')),
  target_id   uuid not null,
  rating      int not null check (rating between 1 and 5),
  title       text,
  comment     text,
  tags        text[] not null default '{}',
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  unique (user_id, target_type, target_id)        -- one review per item per user
);
create index if not exists app_reviews_target_idx on public.app_reviews(target_type, target_id);

create table if not exists public.app_notifications (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references public.app_users(id) on delete cascade,
  title        text not null,
  body         text not null,
  category     text not null default 'general',   -- orders, services, events, offers, general
  data         jsonb not null default '{}',
  read_at      timestamptz,
  created_at   timestamptz not null default now()
);
create index if not exists app_notifications_user_idx on public.app_notifications(user_id, created_at desc);

create table if not exists public.app_support_tickets (
  id          uuid primary key default gen_random_uuid(),
  reference   text not null unique,
  user_id     uuid not null references public.app_users(id) on delete cascade,
  subject     text not null,
  description text not null,
  status      text not null default 'open' check (status in ('open', 'in_progress', 'resolved')),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create index if not exists app_support_tickets_user_idx on public.app_support_tickets(user_id, created_at desc);

-- ---------------------------------------------------------------------
--  updated_at triggers
-- ---------------------------------------------------------------------
do $$
declare t text;
begin
  foreach t in array array['app_users','app_addresses','app_shops','app_products','app_services','app_events',
                           'app_bookings','app_reviews','app_support_tickets']
  loop
    execute format('drop trigger if exists %I_updated_at on public.%I', t, t);
    execute format('create trigger %I_updated_at before update on public.%I
                    for each row execute function public.passwala_set_updated_at()', t, t);
  end loop;
end $$;

-- ---------------------------------------------------------------------
--  Keep shop / service rating in step with reviews
-- ---------------------------------------------------------------------
create or replace function public.app_refresh_target_rating()
returns trigger
language plpgsql
as $$
declare
  r record;
begin
  r := coalesce(new, old);
  if r.target_type = 'shop' then
    update public.app_shops s set
      rating = coalesce((select round(avg(rating)::numeric, 1) from public.app_reviews
                         where target_type = 'shop' and target_id = r.target_id), 0),
      rating_count = (select count(*) from public.app_reviews
                      where target_type = 'shop' and target_id = r.target_id)
    where s.id = r.target_id;
  elsif r.target_type = 'service' then
    update public.app_services s set
      rating = coalesce((select round(avg(rating)::numeric, 1) from public.app_reviews
                         where target_type = 'service' and target_id = r.target_id), 0),
      rating_count = (select count(*) from public.app_reviews
                      where target_type = 'service' and target_id = r.target_id)
    where s.id = r.target_id;
  end if;
  return null;
end;
$$;

drop trigger if exists app_reviews_refresh_rating on public.app_reviews;
create trigger app_reviews_refresh_rating
  after insert or update or delete on public.app_reviews
  for each row execute function public.app_refresh_target_rating();

-- ---------------------------------------------------------------------
--  Atomic operations used by the server (called with supabase.rpc)
-- ---------------------------------------------------------------------

-- Count an email-login try atomically. Returns OK, WRONG or LOCKED.
create or replace function public.app_password_attempt(
  p_user_id uuid, p_ok boolean, p_max_attempts int, p_lock_minutes int)
returns text
language plpgsql
as $$
declare
  u public.app_users%rowtype;
begin
  select * into u from public.app_users where id = p_user_id for update;
  if not found then
    return 'WRONG';
  end if;
  if u.password_locked_until is not null and u.password_locked_until > now() then
    return 'LOCKED';
  end if;
  if p_ok then
    update public.app_users
       set password_failed = 0, password_locked_until = null, last_login_at = now()
     where id = p_user_id;
    return 'OK';
  end if;
  update public.app_users
     set password_failed = u.password_failed + 1,
         password_locked_until = case when u.password_failed + 1 >= p_max_attempts
                                      then now() + make_interval(mins => p_lock_minutes) end
   where id = p_user_id;
  if u.password_failed + 1 >= p_max_attempts then
    update public.app_users set password_failed = 0 where id = p_user_id;
    return 'LOCKED';
  end if;
  return 'WRONG';
end;
$$;
revoke all on function public.app_password_attempt(uuid, boolean, int, int) from public;

-- Store a new email code. Returns OK, WAIT (sent < p_resend_seconds ago)
-- or HOURLY_LIMIT.
create or replace function public.app_email_code_issue(
  p_user_id uuid, p_email text, p_hash text,
  p_ttl_seconds int, p_resend_seconds int, p_max_per_hour int)
returns text
language plpgsql
as $$
declare
  c public.app_email_codes%rowtype;
begin
  insert into public.app_email_codes (user_id, email) values (p_user_id, p_email)
  on conflict (user_id) do nothing;
  select * into c from public.app_email_codes where user_id = p_user_id for update;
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
  update public.app_email_codes set
    email = p_email, code_hash = p_hash, attempts = 0,
    expires_at = now() + make_interval(secs => p_ttl_seconds),
    send_count = c.send_count + 1, window_started_at = c.window_started_at,
    last_sent_at = now()
  where user_id = p_user_id;
  return 'OK';
end;
$$;
revoke all on function public.app_email_code_issue(uuid, text, text, int, int, int) from public;

-- Check an email code. On OK the user's email is marked verified.
-- Returns OK, NO_CODE, EXPIRED, WRONG, TOO_MANY or EMAIL_CHANGED.
create or replace function public.app_email_code_check(
  p_user_id uuid, p_email text, p_hash text, p_max_attempts int)
returns text
language plpgsql
as $$
declare
  c public.app_email_codes%rowtype;
begin
  select * into c from public.app_email_codes where user_id = p_user_id for update;
  if not found or c.code_hash is null then
    return 'NO_CODE';
  end if;
  if c.email <> p_email then
    update public.app_email_codes set code_hash = null where user_id = p_user_id;
    return 'EMAIL_CHANGED';
  end if;
  if c.expires_at < now() then
    update public.app_email_codes set code_hash = null where user_id = p_user_id;
    return 'EXPIRED';
  end if;
  if c.code_hash <> p_hash then
    if c.attempts + 1 >= p_max_attempts then
      update public.app_email_codes set code_hash = null, attempts = 0 where user_id = p_user_id;
      return 'TOO_MANY';
    end if;
    update public.app_email_codes set attempts = c.attempts + 1 where user_id = p_user_id;
    return 'WRONG';
  end if;
  update public.app_email_codes set code_hash = null, attempts = 0 where user_id = p_user_id;
  update public.app_users set email_verified_at = now()
   where id = p_user_id and email = p_email;
  return 'OK';
end;
$$;
revoke all on function public.app_email_code_check(uuid, text, text, int) from public;

-- Take seats from an event. Fails if there are not enough seats left.
create or replace function public.app_reserve_event_seats(p_event_id uuid, p_qty int)
returns void
language plpgsql
as $$
declare
  v_left int;
begin
  if p_qty is null or p_qty <= 0 then
    raise exception 'INVALID_QUANTITY';
  end if;
  select available_seats into v_left
    from public.app_events where id = p_event_id and is_active for update;
  if not found then
    raise exception 'EVENT_NOT_FOUND';
  end if;
  if v_left is null then
    return;                         -- unlimited seats
  end if;
  if v_left < p_qty then
    raise exception 'NOT_ENOUGH_SEATS';
  end if;
  update public.app_events set available_seats = available_seats - p_qty where id = p_event_id;
end;
$$;

-- Give seats back (used when an event booking is cancelled).
create or replace function public.app_release_event_seats(p_event_id uuid, p_qty int)
returns void
language plpgsql
as $$
begin
  update public.app_events
     set available_seats = least(coalesce(total_seats, available_seats + p_qty),
                                 available_seats + p_qty)
   where id = p_event_id and available_seats is not null;
end;
$$;

-- Move money in or out of a wallet and log it. Returns the new balance.
-- p_amount > 0 adds money, p_amount < 0 takes money. Fails on low balance.
create or replace function public.app_apply_wallet_change(
  p_user_id uuid,
  p_amount numeric,
  p_type text,
  p_description text,
  p_booking_id uuid default null
)
returns numeric
language plpgsql
as $$
declare
  v_balance numeric;
begin
  if p_amount = 0 then
    raise exception 'INVALID_AMOUNT';
  end if;
  select wallet_balance into v_balance from public.app_users where id = p_user_id for update;
  if not found then
    raise exception 'USER_NOT_FOUND';
  end if;
  if v_balance + p_amount < 0 then
    raise exception 'INSUFFICIENT_BALANCE';
  end if;
  update public.app_users set wallet_balance = v_balance + p_amount where id = p_user_id;
  insert into public.app_wallet_transactions (user_id, booking_id, type, amount, balance_after, description)
  values (p_user_id, p_booking_id, p_type, abs(p_amount), v_balance + p_amount, p_description);
  return v_balance + p_amount;
end;
$$;

-- Issue a new OTP for a phone, enforcing all send limits in one locked step.
-- Returns OK, LOCKED, WAIT or HOURLY_LIMIT.
create or replace function public.app_otp_issue(
  p_phone text, p_hash text, p_ttl_seconds int, p_resend_seconds int, p_max_per_hour int
)
returns text
language plpgsql
as $$
declare
  r public.app_otp_codes%rowtype;
begin
  insert into public.app_otp_codes (phone, last_sent_at, window_started_at)
  values (p_phone, now() - interval '1 day', now())
  on conflict (phone) do nothing;

  select * into r from public.app_otp_codes where phone = p_phone for update;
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

  update public.app_otp_codes set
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

-- Check an OTP in one locked step, so parallel guesses cannot skip the
-- attempt counter. Returns OK, NO_CODE, EXPIRED, WRONG, LOCKED.
create or replace function public.app_otp_check(
  p_phone text, p_hash text, p_max_attempts int, p_lock_minutes int
)
returns text
language plpgsql
as $$
declare
  r public.app_otp_codes%rowtype;
begin
  select * into r from public.app_otp_codes where phone = p_phone for update;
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
    update public.app_otp_codes set code_hash = null where phone = p_phone;
    return 'EXPIRED';
  end if;
  if r.code_hash = p_hash then
    update public.app_otp_codes set code_hash = null, attempts = 0 where phone = p_phone;
    return 'OK';
  end if;
  if r.attempts + 1 >= p_max_attempts then
    update public.app_otp_codes set code_hash = null, attempts = 0,
      locked_until = now() + make_interval(mins => p_lock_minutes)
    where phone = p_phone;
    return 'LOCKED';
  end if;
  update public.app_otp_codes set attempts = r.attempts + 1 where phone = p_phone;
  return 'WRONG';
end;
$$;

-- Only the server (service_role) may call these.
revoke all on function public.app_otp_issue(text, text, int, int, int) from public;
revoke all on function public.app_otp_check(text, text, int, int) from public;
revoke all on function public.app_reserve_event_seats(uuid, int) from public;
revoke all on function public.app_release_event_seats(uuid, int) from public;
revoke all on function public.app_apply_wallet_change(uuid, numeric, text, text, uuid) from public;

-- ---------------------------------------------------------------------
--  Row Level Security: on everywhere, no public policies.
--  On top of that, the public roles lose all table rights, so even a
--  policy added by mistake later cannot open the data to the anon key.
-- ---------------------------------------------------------------------
do $$
declare t text;
begin
  foreach t in array array['app_users','app_otp_codes','app_email_codes','app_sessions','app_addresses','app_categories','app_shops','app_products',
                           'app_services','app_events','app_bookings','app_booking_items','app_wallet_transactions',
                           'app_saved_items','app_reviews','app_notifications','app_support_tickets']
  loop
    execute format('alter table public.%I enable row level security', t);
  end loop;
end $$;

revoke execute on function public.passwala_set_updated_at() from public;
revoke execute on function public.app_refresh_target_rating() from public;

-- =====================================================================
--  Categories (the only starter data). Shops, products, services and
--  events are added by vendors in the Passwala Business app: nothing
--  made up is inserted here. Test data lives in database/test_seed.sql.
-- =====================================================================
insert into public.app_categories (kind, name, icon, sort_order)
values
  ('shop', 'Grocery', 'local_grocery_store', 1),
  ('shop', 'Pharmacy', 'local_pharmacy', 2),
  ('shop', 'Bakery', 'bakery_dining', 3),
  ('shop', 'Electronics', 'devices', 4),
  ('shop', 'Fashion', 'checkroom', 5),
  ('shop', 'Beauty', 'spa', 6),
  ('shop', 'Stationery', 'edit_note', 7),
  ('shop', 'Hardware', 'hardware', 8),
  ('shop', 'Other Shops', 'storefront', 9),
  ('service', 'Home Cleaning', 'cleaning_services', 1),
  ('service', 'Electrician', 'electrical_services', 2),
  ('service', 'Plumbing', 'plumbing', 3),
  ('service', 'Beauty & Salon', 'face_retouching_natural', 4),
  ('service', 'AC Repair', 'ac_unit', 5),
  ('service', 'Mobile Repair', 'phone_android', 6),
  ('service', 'Carpentry', 'carpenter', 7),
  ('service', 'Painting', 'format_paint', 8),
  ('service', 'Pest Control', 'pest_control', 9),
  ('event', 'Music', 'music_note', 1),
  ('event', 'Workshops', 'school', 2),
  ('event', 'Food & Drinks', 'restaurant', 3),
  ('event', 'Community', 'groups', 4),
  ('event', 'Festival', 'celebration', 5),
  ('event', 'Comedy', 'theater_comedy', 6),
  ('event', 'Sports', 'sports_soccer', 7),
  ('event', 'Education', 'menu_book', 8),
  ('event', 'Business', 'business_center', 9),
  ('event', 'Cultural', 'palette', 10),
  ('event', 'Family', 'family_restroom', 11)
on conflict (kind, name) do nothing;

-- =====================================================================
--  Passwala Pay (also in migrations/2026-12-18_payments.sql)
-- =====================================================================
-- Passwala Pay: wallet top-ups through a payment connector, wallet-to-wallet
-- transfers, and the ledger columns they need. Safe to run more than once.
-- Run in the Supabase SQL editor (also included at the end of schema.sql).

-- ---------------------------------------------------------------------
--  Payments (one row per payment attempt, like a Hyperswitch payment intent)
-- ---------------------------------------------------------------------
create table if not exists public.app_payments (
  id                    uuid primary key default gen_random_uuid(),
  reference             text not null unique,            -- shown to the user, e.g. PAY-7K2Q9X
  user_id               uuid not null references public.app_users(id) on delete cascade,
  purpose               text not null default 'wallet_topup' check (purpose in ('wallet_topup')),
  amount                numeric(12,2) not null check (amount > 0),
  currency              text not null default 'INR',
  status                text not null default 'created'
                        check (status in ('created', 'processing', 'succeeded', 'failed', 'cancelled', 'expired')),
  connector             text not null,                   -- 'razorpay' | 'sandbox'
  connector_ref         text,                            -- the connector's own id (payment link / order)
  connector_payment_id  text,                            -- the connector's payment id once paid
  redirect_url          text,                            -- hosted checkout page, when the connector has one
  idempotency_key       text,
  failure_reason        text,
  expires_at            timestamptz not null default (now() + interval '30 minutes'),
  settled_at            timestamptz,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now()
);
create index if not exists app_payments_user_idx on public.app_payments(user_id, created_at desc);
create unique index if not exists app_payments_idem_idx on public.app_payments(user_id, idempotency_key)
  where idempotency_key is not null;
create unique index if not exists app_payments_connector_ref_idx on public.app_payments(connector, connector_ref)
  where connector_ref is not null;

drop trigger if exists app_payments_updated on public.app_payments;
create trigger app_payments_updated before update on public.app_payments
  for each row execute function public.passwala_set_updated_at();

-- Webhook events already handled, so a connector that retries cannot credit twice.
create table if not exists public.app_payment_events (
  connector   text not null,
  event_id    text not null,
  payment_id  uuid references public.app_payments(id) on delete set null,
  created_at  timestamptz not null default now(),
  primary key (connector, event_id)
);

-- ---------------------------------------------------------------------
--  Wallet ledger: new entry types and links
-- ---------------------------------------------------------------------
alter table public.app_wallet_transactions drop constraint if exists app_wallet_transactions_type_check;
alter table public.app_wallet_transactions add constraint app_wallet_transactions_type_check
  check (type in ('credit', 'debit', 'refund', 'topup', 'transfer_in', 'transfer_out'));
alter table public.app_wallet_transactions add column if not exists payment_id uuid
  references public.app_payments(id) on delete set null;
alter table public.app_wallet_transactions add column if not exists counterparty_id uuid
  references public.app_users(id) on delete set null;
create index if not exists app_wallet_tx_payment_idx on public.app_wallet_transactions(payment_id)
  where payment_id is not null;

-- ---------------------------------------------------------------------
--  Money movement (all-or-nothing, rows locked)
-- ---------------------------------------------------------------------

-- A payment was confirmed by the connector: mark it paid and add the money.
-- Safe to call many times (webhook retries, app polling): only the first call credits.
-- Returns CREDITED or ALREADY.
create or replace function public.app_payment_settle(
  p_payment_id uuid,
  p_connector_payment_id text default null
)
returns text
language plpgsql
as $$
declare
  v_pay     public.app_payments%rowtype;
  v_balance numeric;
begin
  select * into v_pay from public.app_payments where id = p_payment_id for update;
  if not found then
    raise exception 'PAYMENT_NOT_FOUND';
  end if;
  if v_pay.status = 'succeeded' then
    return 'ALREADY';
  end if;
  -- Money really reached the connector, so even a payment we gave up on is credited.
  update public.app_payments
     set status = 'succeeded', settled_at = now(), failure_reason = null,
         connector_payment_id = coalesce(p_connector_payment_id, connector_payment_id)
   where id = p_payment_id;

  select wallet_balance into v_balance from public.app_users where id = v_pay.user_id for update;
  if not found then
    raise exception 'USER_NOT_FOUND';
  end if;
  update public.app_users set wallet_balance = v_balance + v_pay.amount where id = v_pay.user_id;
  insert into public.app_wallet_transactions (user_id, payment_id, type, amount, balance_after, description)
  values (v_pay.user_id, v_pay.id, 'topup', v_pay.amount, v_balance + v_pay.amount,
          'Added money to wallet (' || v_pay.reference || ')');
  return 'CREDITED';
end;
$$;

-- Send money from one wallet to another. Both rows are locked in id order so
-- two opposite transfers can never deadlock. Returns the sender's new balance.
-- Errors: INVALID_AMOUNT, SAME_USER, USER_NOT_FOUND, INSUFFICIENT_BALANCE,
--         DAILY_LIMIT, RECEIVER_LIMIT
create or replace function public.app_wallet_transfer(
  p_from uuid,
  p_to uuid,
  p_amount numeric,
  p_note text,
  p_daily_limit numeric default 25000,
  p_balance_cap numeric default 100000
)
returns numeric
language plpgsql
as $$
declare
  v_from_bal numeric;
  v_to_bal   numeric;
  v_sent_24h numeric;
  v_from_name text;
  v_to_name   text;
begin
  if p_amount is null or p_amount <= 0 then
    raise exception 'INVALID_AMOUNT';
  end if;
  if p_from = p_to then
    raise exception 'SAME_USER';
  end if;

  perform 1 from public.app_users where id in (p_from, p_to) order by id for update;
  select wallet_balance, coalesce(nullif(full_name, ''), 'Passwala user')
    into v_from_bal, v_from_name from public.app_users where id = p_from and is_active;
  if not found then raise exception 'USER_NOT_FOUND'; end if;
  select wallet_balance, coalesce(nullif(full_name, ''), 'Passwala user')
    into v_to_bal, v_to_name from public.app_users where id = p_to and is_active;
  if not found then raise exception 'USER_NOT_FOUND'; end if;

  if v_from_bal < p_amount then
    raise exception 'INSUFFICIENT_BALANCE';
  end if;
  select coalesce(sum(amount), 0) into v_sent_24h from public.app_wallet_transactions
   where user_id = p_from and type = 'transfer_out' and created_at > now() - interval '24 hours';
  if v_sent_24h + p_amount > p_daily_limit then
    raise exception 'DAILY_LIMIT';
  end if;
  if v_to_bal + p_amount > p_balance_cap then
    raise exception 'RECEIVER_LIMIT';
  end if;

  update public.app_users set wallet_balance = v_from_bal - p_amount where id = p_from;
  update public.app_users set wallet_balance = v_to_bal + p_amount where id = p_to;
  insert into public.app_wallet_transactions (user_id, counterparty_id, type, amount, balance_after, description)
  values
    (p_from, p_to, 'transfer_out', p_amount, v_from_bal - p_amount,
     'Sent to ' || v_to_name || coalesce(' – ' || p_note, '')),
    (p_to, p_from, 'transfer_in', p_amount, v_to_bal + p_amount,
     'Received from ' || v_from_name || coalesce(' – ' || p_note, ''));
  return v_from_bal - p_amount;
end;
$$;

revoke all on function public.app_payment_settle(uuid, text) from public;
revoke all on function public.app_wallet_transfer(uuid, uuid, numeric, text, numeric, numeric) from public;

do $$
declare t text;
begin
  foreach t in array array['app_payments', 'app_payment_events']
  loop
    execute format('alter table public.%I enable row level security', t);
  end loop;
end $$;


-- Atomic refund (also in migrations/2026-12-18_atomic_refund.sql)
-- Refund a cancelled wallet booking in ONE step: the money goes back and the
-- booking is marked refunded together, and it can only happen once.
-- (Before, these were two calls: if the second failed the booking stayed "paid".)
-- Returns REFUNDED or NOTHING (not a paid wallet booking / not cancelled / already refunded).
create or replace function public.app_refund_booking(p_booking_id uuid, p_description text)
returns text
language plpgsql
as $$
declare
  v_b       public.app_bookings%rowtype;
  v_balance numeric;
begin
  select * into v_b from public.app_bookings where id = p_booking_id for update;
  if not found then
    raise exception 'BOOKING_NOT_FOUND';
  end if;
  if v_b.status <> 'cancelled' or v_b.payment_method <> 'wallet'
     or v_b.payment_status <> 'paid' or v_b.total <= 0 then
    return 'NOTHING';
  end if;
  select wallet_balance into v_balance from public.app_users where id = v_b.user_id for update;
  if not found then
    return 'NOTHING';
  end if;
  update public.app_users set wallet_balance = v_balance + v_b.total where id = v_b.user_id;
  insert into public.app_wallet_transactions (user_id, booking_id, type, amount, balance_after, description)
  values (v_b.user_id, v_b.id, 'refund', v_b.total, v_balance + v_b.total, p_description);
  update public.app_bookings set payment_status = 'refunded' where id = v_b.id;
  return 'REFUNDED';
end;
$$;

revoke all on function public.app_refund_booking(uuid, text) from public;


-- Own UPI payments (also in migrations/2026-12-18_upi_payments.sql)
-- Own UPI payments: the customer pays your UPI ID and sends the UTR (bank
-- reference); an admin checks it against the bank and approves.
-- One UTR can only ever be used once, even after a rejection.
alter table public.app_payments add column if not exists utr text;
alter table public.app_payments add column if not exists utr_submitted_at timestamptz;
create unique index if not exists app_payments_utr_idx on public.app_payments(utr) where utr is not null;


-- Bank feed auto-match (also in migrations/2026-12-18_bank_feed.sql)
-- Auto-match for own UPI payments: bank credit SMS forwarded to the server.
-- Each open UPI payment gets its own amount (paise), so a credit of that exact
-- amount can only belong to one payment.
create unique index if not exists app_payments_open_upi_amount_idx on public.app_payments(amount)
  where connector = 'upi' and status in ('created', 'processing');

create table if not exists public.app_bank_credits (
  id           uuid primary key default gen_random_uuid(),
  fingerprint  text not null unique,          -- hash of the SMS text: the same SMS is never used twice
  amount       numeric(12,2),
  utr          text,
  payment_id   uuid references public.app_payments(id) on delete set null,
  outcome      text not null,                 -- credited | no_match | utr_mismatch | not_a_credit
  created_at   timestamptz not null default now()
);
alter table public.app_bank_credits enable row level security;


-- ===== 2026-12-16_event_tickets.sql =====
-- Events with several ticket types (price + seats each), several dates
-- (multi-day or tour stops) and an event type. Run once in Supabase.
-- Events with no ticket rows keep working exactly as before (app_events.price).

alter table public.app_events add column if not exists event_type text not null default 'single'
  check (event_type in ('single', 'multi_day', 'tour'));

create table if not exists public.app_event_tickets (
  id              uuid primary key default gen_random_uuid(),
  event_id        uuid not null references public.app_events(id) on delete cascade,
  name            text not null check (char_length(name) between 1 and 60),
  price           numeric(10,2) not null default 0 check (price >= 0),
  total_seats     int check (total_seats >= 0),      -- null = unlimited
  available_seats int check (available_seats >= 0),
  sort_order      int not null default 0,
  is_active       boolean not null default true,
  created_at      timestamptz not null default now()
);
create index if not exists app_event_tickets_event_idx on public.app_event_tickets(event_id);

create table if not exists public.app_event_dates (
  id          uuid primary key default gen_random_uuid(),
  event_id    uuid not null references public.app_events(id) on delete cascade,
  starts_at   timestamptz not null,
  ends_at     timestamptz,
  venue       text,
  city        text,
  sort_order  int not null default 0,
  created_at  timestamptz not null default now()
);
create index if not exists app_event_dates_event_idx on public.app_event_dates(event_id, starts_at);

alter table public.app_bookings add column if not exists ticket_id uuid references public.app_event_tickets(id) on delete set null;
alter table public.app_bookings add column if not exists event_date_id uuid references public.app_event_dates(id) on delete set null;
alter table public.app_bookings add column if not exists ticket_name text;

create or replace function public.app_reserve_ticket_seats(p_ticket_id uuid, p_qty int)
returns void
language plpgsql
as $$
declare
  v_left int;
begin
  if p_qty is null or p_qty <= 0 then
    raise exception 'INVALID_QUANTITY';
  end if;
  select available_seats into v_left
    from public.app_event_tickets where id = p_ticket_id and is_active for update;
  if not found then
    raise exception 'TICKET_NOT_FOUND';
  end if;
  if v_left is not null then
    if v_left < p_qty then
      raise exception 'NOT_ENOUGH_SEATS';
    end if;
    update public.app_event_tickets set available_seats = available_seats - p_qty where id = p_ticket_id;
  end if;
end;
$$;

create or replace function public.app_release_ticket_seats(p_ticket_id uuid, p_qty int)
returns void
language plpgsql
as $$
begin
  update public.app_event_tickets
     set available_seats = available_seats + p_qty
   where id = p_ticket_id and available_seats is not null;
end;
$$;

alter table public.app_event_tickets enable row level security;
alter table public.app_event_dates enable row level security;
revoke all on table public.app_event_tickets from public;
revoke all on table public.app_event_dates from public;
revoke all on function public.app_reserve_ticket_seats(uuid, int) from public;
revoke all on function public.app_release_ticket_seats(uuid, int) from public;


-- ===== 2026-12-16_single_device.sql =====
-- One phone per customer account at a time.
-- Run once in the Supabase SQL editor (existing sessions keep device_id = null
-- and do not block logins until they expire or log out).
alter table public.app_sessions add column if not exists device_id text;
create index if not exists app_sessions_user_device_idx
  on public.app_sessions(user_id, device_id) where revoked_at is null;


-- ===== 2026-12-18_atomic_refund.sql =====
-- Refund a cancelled wallet booking in ONE step: the money goes back and the
-- booking is marked refunded together, and it can only happen once.
-- (Before, these were two calls: if the second failed the booking stayed "paid".)
-- Returns REFUNDED or NOTHING (not a paid wallet booking / not cancelled / already refunded).
create or replace function public.app_refund_booking(p_booking_id uuid, p_description text)
returns text
language plpgsql
as $$
declare
  v_b       public.app_bookings%rowtype;
  v_balance numeric;
begin
  select * into v_b from public.app_bookings where id = p_booking_id for update;
  if not found then
    raise exception 'BOOKING_NOT_FOUND';
  end if;
  if v_b.status <> 'cancelled' or v_b.payment_method <> 'wallet'
     or v_b.payment_status <> 'paid' or v_b.total <= 0 then
    return 'NOTHING';
  end if;
  select wallet_balance into v_balance from public.app_users where id = v_b.user_id for update;
  if not found then
    return 'NOTHING';
  end if;
  update public.app_users set wallet_balance = v_balance + v_b.total where id = v_b.user_id;
  insert into public.app_wallet_transactions (user_id, booking_id, type, amount, balance_after, description)
  values (v_b.user_id, v_b.id, 'refund', v_b.total, v_balance + v_b.total, p_description);
  update public.app_bookings set payment_status = 'refunded' where id = v_b.id;
  return 'REFUNDED';
end;
$$;

revoke all on function public.app_refund_booking(uuid, text) from public;


-- ===== 2026-12-18_bank_feed.sql =====
-- Auto-match for own UPI payments: bank credit SMS forwarded to the server.
-- Each open UPI payment gets its own amount (paise), so a credit of that exact
-- amount can only belong to one payment.
create unique index if not exists app_payments_open_upi_amount_idx on public.app_payments(amount)
  where connector = 'upi' and status in ('created', 'processing');

create table if not exists public.app_bank_credits (
  id           uuid primary key default gen_random_uuid(),
  fingerprint  text not null unique,          -- hash of the SMS text: the same SMS is never used twice
  amount       numeric(12,2),
  utr          text,
  payment_id   uuid references public.app_payments(id) on delete set null,
  outcome      text not null,                 -- credited | no_match | utr_mismatch | not_a_credit
  created_at   timestamptz not null default now()
);
alter table public.app_bank_credits enable row level security;


-- ===== 2026-12-18_payments.sql =====
-- Passwala Pay: wallet top-ups through a payment connector, wallet-to-wallet
-- transfers, and the ledger columns they need. Safe to run more than once.
-- Run in the Supabase SQL editor (also included at the end of schema.sql).

-- ---------------------------------------------------------------------
--  Payments (one row per payment attempt, like a Hyperswitch payment intent)
-- ---------------------------------------------------------------------
create table if not exists public.app_payments (
  id                    uuid primary key default gen_random_uuid(),
  reference             text not null unique,            -- shown to the user, e.g. PAY-7K2Q9X
  user_id               uuid not null references public.app_users(id) on delete cascade,
  purpose               text not null default 'wallet_topup' check (purpose in ('wallet_topup')),
  amount                numeric(12,2) not null check (amount > 0),
  currency              text not null default 'INR',
  status                text not null default 'created'
                        check (status in ('created', 'processing', 'succeeded', 'failed', 'cancelled', 'expired')),
  connector             text not null,                   -- 'razorpay' | 'sandbox'
  connector_ref         text,                            -- the connector's own id (payment link / order)
  connector_payment_id  text,                            -- the connector's payment id once paid
  redirect_url          text,                            -- hosted checkout page, when the connector has one
  idempotency_key       text,
  failure_reason        text,
  expires_at            timestamptz not null default (now() + interval '30 minutes'),
  settled_at            timestamptz,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now()
);
create index if not exists app_payments_user_idx on public.app_payments(user_id, created_at desc);
create unique index if not exists app_payments_idem_idx on public.app_payments(user_id, idempotency_key)
  where idempotency_key is not null;
create unique index if not exists app_payments_connector_ref_idx on public.app_payments(connector, connector_ref)
  where connector_ref is not null;

drop trigger if exists app_payments_updated on public.app_payments;
create trigger app_payments_updated before update on public.app_payments
  for each row execute function public.passwala_set_updated_at();

-- Webhook events already handled, so a connector that retries cannot credit twice.
create table if not exists public.app_payment_events (
  connector   text not null,
  event_id    text not null,
  payment_id  uuid references public.app_payments(id) on delete set null,
  created_at  timestamptz not null default now(),
  primary key (connector, event_id)
);

-- ---------------------------------------------------------------------
--  Wallet ledger: new entry types and links
-- ---------------------------------------------------------------------
alter table public.app_wallet_transactions drop constraint if exists app_wallet_transactions_type_check;
alter table public.app_wallet_transactions add constraint app_wallet_transactions_type_check
  check (type in ('credit', 'debit', 'refund', 'topup', 'transfer_in', 'transfer_out'));
alter table public.app_wallet_transactions add column if not exists payment_id uuid
  references public.app_payments(id) on delete set null;
alter table public.app_wallet_transactions add column if not exists counterparty_id uuid
  references public.app_users(id) on delete set null;
create index if not exists app_wallet_tx_payment_idx on public.app_wallet_transactions(payment_id)
  where payment_id is not null;

-- ---------------------------------------------------------------------
--  Money movement (all-or-nothing, rows locked)
-- ---------------------------------------------------------------------

-- A payment was confirmed by the connector: mark it paid and add the money.
-- Safe to call many times (webhook retries, app polling): only the first call credits.
-- Returns CREDITED or ALREADY.
create or replace function public.app_payment_settle(
  p_payment_id uuid,
  p_connector_payment_id text default null
)
returns text
language plpgsql
as $$
declare
  v_pay     public.app_payments%rowtype;
  v_balance numeric;
begin
  select * into v_pay from public.app_payments where id = p_payment_id for update;
  if not found then
    raise exception 'PAYMENT_NOT_FOUND';
  end if;
  if v_pay.status = 'succeeded' then
    return 'ALREADY';
  end if;
  -- Money really reached the connector, so even a payment we gave up on is credited.
  update public.app_payments
     set status = 'succeeded', settled_at = now(), failure_reason = null,
         connector_payment_id = coalesce(p_connector_payment_id, connector_payment_id)
   where id = p_payment_id;

  select wallet_balance into v_balance from public.app_users where id = v_pay.user_id for update;
  if not found then
    raise exception 'USER_NOT_FOUND';
  end if;
  update public.app_users set wallet_balance = v_balance + v_pay.amount where id = v_pay.user_id;
  insert into public.app_wallet_transactions (user_id, payment_id, type, amount, balance_after, description)
  values (v_pay.user_id, v_pay.id, 'topup', v_pay.amount, v_balance + v_pay.amount,
          'Added money to wallet (' || v_pay.reference || ')');
  return 'CREDITED';
end;
$$;

-- Send money from one wallet to another. Both rows are locked in id order so
-- two opposite transfers can never deadlock. Returns the sender's new balance.
-- Errors: INVALID_AMOUNT, SAME_USER, USER_NOT_FOUND, INSUFFICIENT_BALANCE,
--         DAILY_LIMIT, RECEIVER_LIMIT
create or replace function public.app_wallet_transfer(
  p_from uuid,
  p_to uuid,
  p_amount numeric,
  p_note text,
  p_daily_limit numeric default 25000,
  p_balance_cap numeric default 100000
)
returns numeric
language plpgsql
as $$
declare
  v_from_bal numeric;
  v_to_bal   numeric;
  v_sent_24h numeric;
  v_from_name text;
  v_to_name   text;
begin
  if p_amount is null or p_amount <= 0 then
    raise exception 'INVALID_AMOUNT';
  end if;
  if p_from = p_to then
    raise exception 'SAME_USER';
  end if;

  perform 1 from public.app_users where id in (p_from, p_to) order by id for update;
  select wallet_balance, coalesce(nullif(full_name, ''), 'Passwala user')
    into v_from_bal, v_from_name from public.app_users where id = p_from and is_active;
  if not found then raise exception 'USER_NOT_FOUND'; end if;
  select wallet_balance, coalesce(nullif(full_name, ''), 'Passwala user')
    into v_to_bal, v_to_name from public.app_users where id = p_to and is_active;
  if not found then raise exception 'USER_NOT_FOUND'; end if;

  if v_from_bal < p_amount then
    raise exception 'INSUFFICIENT_BALANCE';
  end if;
  select coalesce(sum(amount), 0) into v_sent_24h from public.app_wallet_transactions
   where user_id = p_from and type = 'transfer_out' and created_at > now() - interval '24 hours';
  if v_sent_24h + p_amount > p_daily_limit then
    raise exception 'DAILY_LIMIT';
  end if;
  if v_to_bal + p_amount > p_balance_cap then
    raise exception 'RECEIVER_LIMIT';
  end if;

  update public.app_users set wallet_balance = v_from_bal - p_amount where id = p_from;
  update public.app_users set wallet_balance = v_to_bal + p_amount where id = p_to;
  insert into public.app_wallet_transactions (user_id, counterparty_id, type, amount, balance_after, description)
  values
    (p_from, p_to, 'transfer_out', p_amount, v_from_bal - p_amount,
     'Sent to ' || v_to_name || coalesce(' – ' || p_note, '')),
    (p_to, p_from, 'transfer_in', p_amount, v_to_bal + p_amount,
     'Received from ' || v_from_name || coalesce(' – ' || p_note, ''));
  return v_from_bal - p_amount;
end;
$$;

revoke all on function public.app_payment_settle(uuid, text) from public;
revoke all on function public.app_wallet_transfer(uuid, uuid, numeric, text, numeric, numeric) from public;

do $$
declare t text;
begin
  foreach t in array array['app_payments', 'app_payment_events']
  loop
    execute format('alter table public.%I enable row level security', t);
  end loop;
end $$;


-- ===== 2026-12-18_upi_payments.sql =====
-- Own UPI payments: the customer pays your UPI ID and sends the UTR (bank
-- reference); an admin checks it against the bank and approves.
-- One UTR can only ever be used once, even after a rejection.
alter table public.app_payments add column if not exists utr text;
alter table public.app_payments add column if not exists utr_submitted_at timestamptz;
create unique index if not exists app_payments_utr_idx on public.app_payments(utr) where utr is not null;


-- ===== festivals.sql =====
-- Festival greetings: the Passwala app shows a card on Home on these days.
-- Run in Supabase SQL Editor after schema.sql. Safe to run again: it adds
-- missing festivals and never changes ones the admin already edited.
--
-- Lunar festival dates move every year: add next year's dates from the
-- admin panel (Festivals page). Dates below are from panchang calendars for
-- India; regional observance can differ by a day.

create table if not exists public.app_festivals (
  id          uuid primary key default gen_random_uuid(),
  name        text not null check (char_length(name) between 2 and 60),
  greeting    text not null check (char_length(greeting) between 2 and 60),
  message     text not null default '' check (char_length(message) <= 200),
  emoji       text not null default '🎉' check (char_length(emoji) between 1 and 8),
  theme       text not null default 'saffron'
              check (theme in ('saffron', 'marigold', 'rose', 'royal', 'leaf', 'sky', 'tricolour')),
  starts_on   date not null,
  ends_on     date not null,
  is_active   boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  constraint app_festivals_dates check (ends_on >= starts_on and ends_on - starts_on <= 15),
  constraint app_festivals_name_start unique (name, starts_on)
);

-- Picture on the card: one of the illustrations bundled in the app
-- (passwala/assets/festivals/<art>.png). Empty: the emoji is shown.
alter table public.app_festivals add column if not exists art text;
alter table public.app_festivals drop constraint if exists app_festivals_art;
alter table public.app_festivals add constraint app_festivals_art check (art is null or art ~ '^[a-z0-9_]{2,30}$');

create index if not exists app_festivals_days on public.app_festivals (starts_on, ends_on) where is_active;

drop trigger if exists app_festivals_updated_at on public.app_festivals;
create trigger app_festivals_updated_at before update on public.app_festivals
for each row execute function public.passwala_set_updated_at();

alter table public.app_festivals enable row level security;

insert into public.app_festivals (name, greeting, message, emoji, theme, starts_on, ends_on) values
  ('Christmas',          'Merry Christmas',          'Joy, cake and warm wishes to you and your family.',                       '🎄', 'leaf',      '2026-12-25', '2026-12-25'),
  ('New Year',           'Happy New Year 2027',      'A fresh start. Wishing you a healthy and happy year ahead.',              '🎉', 'royal',     '2027-01-01', '2027-01-01'),
  ('Uttarayan',          'Happy Uttarayan',          'Kai po che! Clear skies and high kites to you.',                          '🪁', 'sky',       '2027-01-14', '2027-01-15'),
  ('Republic Day',       'Happy Republic Day',       'Proud to be Indian. Jai Hind!',                                           '🇮🇳', 'tricolour', '2027-01-26', '2027-01-26'),
  ('Vasant Panchami',    'Happy Vasant Panchami',    'May Maa Saraswati bless you with wisdom and joy.',                        '🌼', 'marigold',  '2027-02-11', '2027-02-11'),
  ('Maha Shivratri',     'Happy Maha Shivratri',     'Har Har Mahadev! May Lord Shiva bless your home.',                        '🔱', 'royal',     '2027-03-06', '2027-03-06'),
  ('Holi',               'Happy Holi',               'Rang, gulal and lots of smiles. Have a colourful Holi!',                 '🎨', 'rose',      '2027-03-21', '2027-03-22'),
  ('Ram Navami',         'Happy Ram Navami',         'Jai Shri Ram! Wishing you peace and happiness.',                          '🏹', 'saffron',   '2027-04-15', '2027-04-15'),
  ('Independence Day',   'Happy Independence Day',   'Celebrating freedom with pride. Jai Hind!',                               '🇮🇳', 'tricolour', '2027-08-15', '2027-08-15'),
  ('Raksha Bandhan',     'Happy Raksha Bandhan',     'Celebrating the bond of love between brothers and sisters.',              '🪢', 'rose',      '2027-08-17', '2027-08-17'),
  ('Janmashtami',        'Happy Janmashtami',        'Jai Shri Krishna! May Kanha fill your life with joy.',                    '🦚', 'sky',       '2027-08-25', '2027-08-25'),
  ('Ganesh Chaturthi',   'Happy Ganesh Chaturthi',   'Ganpati Bappa Morya! May every new start be blessed.',                    '🐘', 'saffron',   '2027-09-04', '2027-09-04'),
  ('Navratri',           'Happy Navratri',           'Nine nights of garba, devotion and joy. Jai Mata Di!',                    '💃', 'rose',      '2027-09-30', '2027-10-08'),
  ('Gandhi Jayanti',     'Gandhi Jayanti',           'Remembering Bapu: truth, peace and kindness.',                            '🕊️', 'leaf',      '2027-10-02', '2027-10-02'),
  ('Dussehra',           'Happy Dussehra',           'Victory of good over evil. Happy Vijayadashami!',                         '🏹', 'saffron',   '2027-10-09', '2027-10-09'),
  ('Dhanteras',          'Happy Dhanteras',          'Wishing you health, wealth and good fortune.',                            '🪙', 'marigold',  '2027-10-27', '2027-10-27'),
  ('Diwali',             'Happy Diwali',             'May the festival of lights bring joy and prosperity to your home.',       '🪔', 'marigold',  '2027-10-28', '2027-10-29'),
  ('Gujarati New Year',  'Saal Mubarak',             'Nutan Varshabhinandan! Wishing you a wonderful new year.',                '✨', 'saffron',   '2027-10-30', '2027-10-30'),
  ('Bhai Dooj',          'Happy Bhai Dooj',          'Love and blessings to every brother and sister.',                         '🪔', 'rose',      '2027-10-31', '2027-10-31'),
  ('Christmas',          'Merry Christmas',          'Joy, cake and warm wishes to you and your family.',                       '🎄', 'leaf',      '2027-12-25', '2027-12-25')
on conflict (name, starts_on) do nothing;

-- A picture for every festival above (only where none was picked yet).
update public.app_festivals f set art = v.art
from (values
  ('Christmas', 'christmas'), ('New Year', 'newyear'), ('Uttarayan', 'uttarayan'), ('Republic Day', 'republic'),
  ('Vasant Panchami', 'vasant'), ('Maha Shivratri', 'shivratri'), ('Holi', 'holi'), ('Ram Navami', 'ramnavami'),
  ('Independence Day', 'independence'), ('Raksha Bandhan', 'raksha'), ('Janmashtami', 'janmashtami'),
  ('Ganesh Chaturthi', 'ganesh'), ('Navratri', 'navratri'), ('Gandhi Jayanti', 'gandhi'), ('Dussehra', 'dussehra'),
  ('Dhanteras', 'dhanteras'), ('Diwali', 'diwali'), ('Gujarati New Year', 'saalmubarak'), ('Bhai Dooj', 'bhaidooj')
) as v(name, art)
where f.name = v.name and f.art is null;

-- ---------------------------------------------------------------------
--  Rides (customer books a rider; riders take it in the vendor app)
--  Prices come from app_ride_settings ('pricing'), edited in the admin panel.
-- ---------------------------------------------------------------------
create table if not exists public.app_ride_settings (
  key         text primary key,
  value       jsonb not null,
  updated_at  timestamptz not null default now()
);

create table if not exists public.app_rides (
  id              uuid primary key default gen_random_uuid(),
  reference       text not null unique,                    -- RD-7K2Q9X
  user_id         uuid not null references public.app_users(id) on delete cascade,
  rider_id        uuid,                                    -- app_vendors.id of the rider (no foreign key: other file)
  vehicle_type    text not null check (vehicle_type in ('bike', 'auto', 'car')),
  status          text not null default 'requested'
                    check (status in ('requested', 'accepted', 'arrived', 'started', 'completed', 'cancelled')),
  pickup_address  text not null,
  pickup_lat      double precision not null,
  pickup_lng      double precision not null,
  drop_address    text not null,
  drop_lat        double precision not null,
  drop_lng        double precision not null,
  distance_km     numeric(7,2) not null,
  fare            numeric(10,2) not null check (fare >= 0),
  fare_note       text,                                    -- e.g. "Evening rush x1.25"
  for_other       boolean not null default false,          -- booked for someone else
  passenger_name  text,
  passenger_phone text,
  start_otp       text not null,                           -- 4 digits, told to the rider to start the trip
  cancelled_by    text check (cancelled_by in ('customer', 'rider', 'admin', 'system')),
  cancel_reason   text,
  created_at      timestamptz not null default now(),
  accepted_at     timestamptz,
  arrived_at      timestamptz,
  started_at      timestamptz,
  completed_at    timestamptz,
  cancelled_at    timestamptz,
  rating          smallint check (rating between 1 and 5),   -- the customer rates the rider
  rating_comment  text,
  rated_at        timestamptz
);
alter table public.app_rides add column if not exists rating smallint check (rating between 1 and 5);
alter table public.app_rides add column if not exists rating_comment text;
alter table public.app_rides add column if not exists rated_at timestamptz;
create index if not exists app_rides_user on public.app_rides (user_id, created_at desc);
create index if not exists app_rides_rider on public.app_rides (rider_id, created_at desc);
create index if not exists app_rides_open on public.app_rides (vehicle_type, created_at) where status = 'requested';
alter table public.app_ride_settings enable row level security;
alter table public.app_rides enable row level security;


-- ===== 2026-12-22_event_fields.sql =====
-- Phase 3 (events): publication status, booking window, event information,
-- map pin, featured flag and tour details. Only adds columns; safe to re-run.
-- is_active stays the switch the customer app reads: the server keeps it equal
-- to (status = 'published').
alter table public.app_events add column if not exists status text not null default 'published';
alter table public.app_events drop constraint if exists app_events_status_check;
alter table public.app_events add constraint app_events_status_check
  check (status in ('draft', 'published', 'cancelled'));
-- Events that were already hidden count as cancelled, not published.
update public.app_events set status = 'cancelled' where not is_active and status = 'published';

alter table public.app_events add column if not exists booking_opens_at    timestamptz;  -- null = open now
alter table public.app_events add column if not exists booking_closes_at   timestamptz;  -- null = until it starts
alter table public.app_events add column if not exists terms               text;
alter table public.app_events add column if not exists cancellation_policy text;
alter table public.app_events add column if not exists instructions        text;
alter table public.app_events add column if not exists age_guidance        text;
alter table public.app_events add column if not exists venue_address       text;
alter table public.app_events add column if not exists latitude            double precision;
alter table public.app_events add column if not exists longitude           double precision;
alter table public.app_events add column if not exists is_featured         boolean not null default false;
alter table public.app_events add column if not exists cancelled_at        timestamptz;
-- Tours (event_type = 'tour')
alter table public.app_events add column if not exists start_location      text;
alter table public.app_events add column if not exists destination         text;
alter table public.app_events add column if not exists returns_at          timestamptz;
alter table public.app_events add column if not exists itinerary           text;
alter table public.app_events add column if not exists inclusions          text;
alter table public.app_events add column if not exists exclusions          text;

alter table public.app_events drop constraint if exists app_events_booking_window_check;
alter table public.app_events add constraint app_events_booking_window_check
  check (booking_opens_at is null or booking_closes_at is null or booking_opens_at < booking_closes_at);
alter table public.app_events drop constraint if exists app_events_map_pin_check;
alter table public.app_events add constraint app_events_map_pin_check
  check ((latitude is null) = (longitude is null)
     and (latitude is null or latitude between -90 and 90)
     and (longitude is null or longitude between -180 and 180));

create index if not exists app_events_featured_idx on public.app_events(starts_at) where is_featured and is_active;

-- ===== 2026-12-22_stock_services_date_seats.sql =====
-- Phase 3 (rest): product stock + category, service address/hours/pricing,
-- and ticket seats per event date. Only adds columns/functions; safe to re-run.

-- ---- Products: real stock count (null = not counted), category, brand
alter table public.app_products add column if not exists stock_qty    int check (stock_qty >= 0);
alter table public.app_products add column if not exists reorder_level int check (reorder_level >= 0);
alter table public.app_products add column if not exists category     text;
alter table public.app_products add column if not exists brand        text;
create index if not exists app_products_shop_category_idx on public.app_products(shop_id, category);

-- Takes stock for an order in one step: every line or none.
-- p_ids[i] is a product, p_qtys[i] how many. Raises OUT_OF_STOCK:<name>.
drop function if exists public.app_take_product_stock(jsonb);
create or replace function public.app_take_product_stock(p_ids uuid[], p_qtys int[])
returns void
language plpgsql
as $$
declare
  i int;
  p public.app_products%rowtype;
begin
  if coalesce(array_length(p_ids, 1), 0) <> coalesce(array_length(p_qtys, 1), 0) then
    raise exception 'BAD_ITEMS';
  end if;
  for i in 1 .. coalesce(array_length(p_ids, 1), 0) loop
    select * into p from public.app_products where id = p_ids[i] for update;
    if not found then
      raise exception 'PRODUCT_NOT_FOUND';
    end if;
    if p.stock_qty is not null then
      if p.stock_qty < p_qtys[i] then
        raise exception 'OUT_OF_STOCK:%', p.name;
      end if;
      update public.app_products
         set stock_qty = stock_qty - p_qtys[i],
             in_stock = (stock_qty - p_qtys[i]) > 0
       where id = p.id;
    end if;
  end loop;
end;
$$;

-- Gives stock back when an order is cancelled.
create or replace function public.app_return_product_stock(p_booking_id uuid)
returns void
language plpgsql
as $$
begin
  update public.app_products pr
     set stock_qty = pr.stock_qty + bi.quantity,
         in_stock = case when pr.stock_qty = 0 then true else pr.in_stock end
    from public.app_booking_items bi
   where bi.booking_id = p_booking_id and bi.product_id = pr.id and pr.stock_qty is not null;
end;
$$;
revoke all on function public.app_take_product_stock(uuid[], int[]) from public;
revoke all on function public.app_return_product_stock(uuid) from public;

-- ---- Services: where, when, and how they are priced
alter table public.app_services add column if not exists address          text;
alter table public.app_services add column if not exists latitude         double precision;
alter table public.app_services add column if not exists longitude        double precision;
-- {"mon": ["09:00", "18:00"], "tue": [...], ...}; a missing day = closed; null = not set
alter table public.app_services add column if not exists working_hours    jsonb;
alter table public.app_services add column if not exists pricing_type     text not null default 'fixed';
alter table public.app_services add column if not exists price_max        numeric(10,2) check (price_max >= 0);
alter table public.app_services add column if not exists service_location text not null default 'customer';
alter table public.app_services add column if not exists inclusions       text;
alter table public.app_services add column if not exists exclusions       text;
alter table public.app_services drop constraint if exists app_services_pricing_type_check;
alter table public.app_services add constraint app_services_pricing_type_check
  check (pricing_type in ('fixed', 'starting_from', 'hourly', 'quote'));
alter table public.app_services drop constraint if exists app_services_location_check;
alter table public.app_services add constraint app_services_location_check
  check (service_location in ('customer', 'provider', 'both'));
alter table public.app_services drop constraint if exists app_services_map_pin_check;
alter table public.app_services add constraint app_services_map_pin_check
  check ((latitude is null) = (longitude is null));
alter table public.app_services drop constraint if exists app_services_price_range_check;
alter table public.app_services add constraint app_services_price_range_check
  check (price_max is null or price_max >= base_price);

-- ---- Event tickets: seats per date, and what a ticket is valid for
-- event_date_id set   = this ticket type's seats belong to that one date
-- event_date_id null  = seats shared across the event's dates
-- valid_for 'date'    = entry on the one date chosen when booking
-- valid_for 'all'     = a pass for every date of the event
alter table public.app_event_tickets add column if not exists event_date_id uuid
  references public.app_event_dates(id) on delete cascade;
alter table public.app_event_tickets add column if not exists valid_for text not null default 'date';
alter table public.app_event_tickets drop constraint if exists app_event_tickets_valid_for_check;
alter table public.app_event_tickets add constraint app_event_tickets_valid_for_check
  check (valid_for in ('date', 'all'));
alter table public.app_event_tickets drop constraint if exists app_event_tickets_pass_check;
alter table public.app_event_tickets add constraint app_event_tickets_pass_check
  check (not (valid_for = 'all' and event_date_id is not null));
create index if not exists app_event_tickets_date_idx on public.app_event_tickets(event_date_id);

-- ===== 2026-12-24_coupons.sql =====
-- Coupon codes made in the admin panel.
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

-- Deleting an account keeps it for 24 hours (the owner can recover it), then
-- the server erases it.
alter table public.app_users add column if not exists deleted_at timestamptz;
create index if not exists app_users_deleted_idx on public.app_users(deleted_at) where deleted_at is not null;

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

-- Auto approve: a UPI payment is accepted as soon as the customer sends its
-- UTR, and the admin checks the bank later (admin panel -> Payments).

-- null = approved by hand | auto = accepted, bank not checked yet
-- checked = seen in the bank | not_received = the money never came
alter table public.app_payments add column if not exists review text;
alter table public.app_payments drop constraint if exists app_payments_review;
alter table public.app_payments add constraint app_payments_review
  check (review is null or review in ('auto', 'checked', 'not_received'));
create index if not exists app_payments_review_idx on public.app_payments(created_at) where review = 'auto';
