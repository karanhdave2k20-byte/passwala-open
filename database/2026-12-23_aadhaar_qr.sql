-- Aadhaar QR verification (vendor app → Complete profile → Aadhaar → Scan QR).
-- Run once on Neon (SQL Editor). Safe to run again. Adds 3 empty columns;
-- no existing data changes.
alter table public.app_vendors add column if not exists aadhaar_verified_at timestamptz;
alter table public.app_vendors add column if not exists aadhaar_verified_name text;
alter table public.app_vendors add column if not exists aadhaar_ref_hash text;
create unique index if not exists app_vendors_aadhaar_ref_hash_key
  on public.app_vendors (aadhaar_ref_hash) where aadhaar_ref_hash is not null;
