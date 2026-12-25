-- Auto approve: a UPI payment is accepted as soon as the customer sends its
-- UTR, and the admin checks the bank later (admin panel -> Payments).
-- Run once on Neon (SQL Editor), after the 2026-12-24 files. Safe to run
-- again. Adds 1 empty column and 1 index. No existing data changes.

-- null = approved by hand | auto = accepted, bank not checked yet
-- checked = seen in the bank | not_received = the money never came
alter table public.app_payments add column if not exists review text;
alter table public.app_payments drop constraint if exists app_payments_review;
alter table public.app_payments add constraint app_payments_review
  check (review is null or review in ('auto', 'checked', 'not_received'));
create index if not exists app_payments_review_idx on public.app_payments(created_at) where review = 'auto';
