-- Sales returns (বিক্রি ফেরত). The app records returns in its local SQLite
-- sale_returns table; this table mirrors it so the report screens can fall
-- back to Supabase when the local cache is empty.

create table if not exists public.sale_returns (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  sale_id uuid,
  sale_number text,
  customer_id uuid,
  customer_name text,
  amount numeric not null default 0,
  profit_reversed numeric not null default 0,
  items_json jsonb not null default '[]'::jsonb,
  note text,
  return_date timestamptz not null default now(),
  created_at timestamptz not null default now()
);

create index if not exists idx_sale_returns_user_date
  on public.sale_returns (user_id, return_date desc);

alter table public.sale_returns enable row level security;

drop policy if exists "sale_returns_owner_all" on public.sale_returns;
create policy "sale_returns_owner_all" on public.sale_returns
  for all
  using (user_id = auth.uid())
  with check (user_id = auth.uid());
