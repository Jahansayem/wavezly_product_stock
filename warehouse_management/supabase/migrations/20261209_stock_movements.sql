-- Stock ledger (স্টকের ইতিহাস). One append-only row per stock change:
-- sale, purchase, return, manual adjustment or opening stock. The app writes
-- rows to its local SQLite stock_movements table and syncs them here; the
-- columns must match the local table (the sync pull copies every column).
--
-- product_id and reference_id are text, not uuid: some legacy local product
-- ids are not UUIDs and the ledger must still sync for them.

create table if not exists public.stock_movements (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  product_id text,
  product_name text not null,
  quantity_change integer not null,
  qty_before integer,
  qty_after integer,
  type text not null
    check (type in ('sale', 'purchase', 'return', 'adjustment', 'opening')),
  reference_id text,
  reference_label text,
  note text,
  created_by_name text,
  created_at timestamptz not null default now(),
  -- Equal to created_at (rows are never edited); lets the app's incremental
  -- pull filter on updated_at like every other synced table.
  updated_at timestamptz not null default now()
);

create index if not exists idx_stock_movements_user_date
  on public.stock_movements (user_id, created_at desc);

create index if not exists idx_stock_movements_user_updated
  on public.stock_movements (user_id, updated_at);

alter table public.stock_movements enable row level security;

-- Append-only: owners can read and insert their rows, never edit or delete.
drop policy if exists "stock_movements_owner_select" on public.stock_movements;
create policy "stock_movements_owner_select" on public.stock_movements
  for select
  using (user_id = auth.uid());

drop policy if exists "stock_movements_owner_insert" on public.stock_movements;
create policy "stock_movements_owner_insert" on public.stock_movements
  for insert
  with check (user_id = auth.uid());

-- Realtime: deliver new rows to the user's other devices.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'stock_movements'
  ) then
    alter publication supabase_realtime add table public.stock_movements;
  end if;
end $$;
