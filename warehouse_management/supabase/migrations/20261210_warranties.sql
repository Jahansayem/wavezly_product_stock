-- Warranty tracker (ওয়ারেন্টি). One row per warrantied unit, created at sale
-- checkout or added by hand. The app writes rows to its local SQLite
-- warranties table and syncs them here; the columns must match the local
-- table (the sync pull copies every column).
--
-- product_id, sale_id and customer_id are text, not uuid: some legacy local
-- ids are not UUIDs and warranties must still sync for them.

create table if not exists public.warranties (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  product_id text,
  product_name text not null,
  sale_id text,
  customer_id text,
  customer_name text,
  customer_phone text,
  serial text,
  sold_at timestamptz not null,
  period_months integer not null default 0,
  expires_at timestamptz not null,
  status text not null default 'active'
    check (status in ('active', 'claimed', 'void')),
  claim_notes text,
  claimed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_warranties_user_expiry
  on public.warranties (user_id, expires_at);

create index if not exists idx_warranties_user_updated
  on public.warranties (user_id, updated_at);

alter table public.warranties enable row level security;

drop policy if exists "warranties_owner_select" on public.warranties;
create policy "warranties_owner_select" on public.warranties
  for select using (user_id = auth.uid());

drop policy if exists "warranties_owner_insert" on public.warranties;
create policy "warranties_owner_insert" on public.warranties
  for insert with check (user_id = auth.uid());

drop policy if exists "warranties_owner_update" on public.warranties;
create policy "warranties_owner_update" on public.warranties
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists "warranties_owner_delete" on public.warranties;
create policy "warranties_owner_delete" on public.warranties
  for delete using (user_id = auth.uid());

-- Product warranty settings and optional serial (the app's products push
-- sends these columns).
alter table public.products add column if not exists warranty_enabled boolean default false;
alter table public.products add column if not exists warranty_duration integer;
alter table public.products add column if not exists warranty_unit text;
alter table public.products add column if not exists serial_number text;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'warranties'
  ) then
    alter publication supabase_realtime add table public.warranties;
  end if;
end $$;
