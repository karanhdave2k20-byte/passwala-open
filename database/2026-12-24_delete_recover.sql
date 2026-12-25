-- Deleting an account keeps it for 24 hours, so the owner can recover it.
-- After that the servers erase it for good and the number is free again.
-- Run once on Neon (SQL Editor). Safe to run again. Adds 3 empty columns and
-- 2 indexes. No existing data changes.

alter table public.app_users   add column if not exists deleted_at timestamptz;
alter table public.app_vendors add column if not exists deleted_at timestamptz;
-- Which shops, services and events were open when the account was deleted, so
-- that recovering it opens exactly those again.
alter table public.app_vendors add column if not exists deleted_hidden jsonb;

create index if not exists app_users_deleted_idx   on public.app_users(deleted_at)   where deleted_at is not null;
create index if not exists app_vendors_deleted_idx on public.app_vendors(deleted_at) where deleted_at is not null;
