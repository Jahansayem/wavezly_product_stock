-- Payment QR (বিকাশ/নগদ/রকেট কিউ আর). One row per wallet per shop: the
-- shop's account number and name, an optional uploaded QR image, and whether
-- to print the QR on receipts / show it on the online shop. The app writes
-- its local SQLite payment_qr table and syncs it here; the columns must
-- match the local table (the sync pull copies every column).
--
-- business_id and reset_at are added by 20261211_business_partitioning.sql,
-- which lists payment_qr in its shop tables, so this file runs before it.

create table if not exists public.payment_qr (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  provider text not null check (provider in ('bkash', 'nagad', 'rocket')),
  account_type text not null default 'personal'
    check (account_type in ('personal', 'merchant')),
  account_number text not null default '',
  account_name text,
  qr_image_url text,
  print_on_receipt boolean not null default false,
  show_online boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_payment_qr_user_updated
  on public.payment_qr (user_id, updated_at);

alter table public.payment_qr enable row level security;

drop policy if exists "payment_qr_owner_select" on public.payment_qr;
create policy "payment_qr_owner_select" on public.payment_qr
  for select using (user_id = auth.uid());

drop policy if exists "payment_qr_owner_insert" on public.payment_qr;
create policy "payment_qr_owner_insert" on public.payment_qr
  for insert with check (user_id = auth.uid());

drop policy if exists "payment_qr_owner_update" on public.payment_qr;
create policy "payment_qr_owner_update" on public.payment_qr
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists "payment_qr_owner_delete" on public.payment_qr;
create policy "payment_qr_owner_delete" on public.payment_qr
  for delete using (user_id = auth.uid());

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'payment_qr'
  ) then
    alter publication supabase_realtime add table public.payment_qr;
  end if;
end $$;

-- Uploaded QR images. Public bucket: the public URL is printed and shared,
-- so reading it needs no policy. Listing and writes are limited to the user's
-- own folder ({user_id}/qr_...); removing a file also needs the select one.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'payment-qr',
  'payment-qr',
  true,
  5242880,
  array['image/jpeg', 'image/jpg', 'image/png', 'image/webp']
)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Users can read their payment QR images" on storage.objects;
create policy "Users can read their payment QR images"
  on storage.objects for select
  to authenticated
  using (
    bucket_id = 'payment-qr'
    and (auth.uid())::text = (storage.foldername(name))[1]
  );

drop policy if exists "Users can upload payment QR images" on storage.objects;
create policy "Users can upload payment QR images"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'payment-qr'
    and (auth.uid())::text = (storage.foldername(name))[1]
  );

drop policy if exists "Users can update their payment QR images" on storage.objects;
create policy "Users can update their payment QR images"
  on storage.objects for update
  to authenticated
  using (
    bucket_id = 'payment-qr'
    and (auth.uid())::text = (storage.foldername(name))[1]
  );

drop policy if exists "Users can delete their payment QR images" on storage.objects;
create policy "Users can delete their payment QR images"
  on storage.objects for delete
  to authenticated
  using (
    bucket_id = 'payment-qr'
    and (auth.uid())::text = (storage.foldername(name))[1]
  );
