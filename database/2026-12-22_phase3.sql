-- Passwala Phase 3: event fields + stock, services, seats per date.
-- Paste into the Neon SQL Editor and Run. Safe to run more than once.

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