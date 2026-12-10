-- Online orders (অনলাইন অর্ডার) placed on a store's public storefront
-- (slug.halkhata.shop) and handled in the app's অর্ডার লিস্ট screen.
--
-- Server-only like online_stores: the app reads and updates these tables
-- directly (no SQLite copy, not in the app's sync tables). When the owner
-- confirms an order, the app records an ordinary sale through its offline
-- sale path and stores that sale's id in sale_id.
--
-- The storefront never inserts rows itself: it calls place_online_order(),
-- which prices the items from the owner's products, adds the delivery charge
-- and computes the fraud score.
--
-- Fraud score: how often this phone's earlier online orders, across every
-- store, ended cancelled. score = least(100, cancelled * 25
-- + (25 if cancelled > 0 and none delivered)). The app shows < 25 as low,
-- 25-49 as medium and >= 50 as high risk.
--
-- Depends on: online_stores (20261213), set_default_business_id
-- (20261211), get_effective_owner / current_effective_owner (user
-- management setup).

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------

create table if not exists public.online_orders (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.online_stores (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  business_id uuid references public.user_business_profiles (id) on delete set null,
  order_number text not null unique,
  customer_name text not null check (length(btrim(customer_name)) > 0),
  -- Normalised to 01XXXXXXXXX by place_online_order.
  customer_phone text not null,
  customer_address text not null,
  note text,
  status text not null default 'new'
    check (status in ('new', 'confirmed', 'shipped', 'delivered', 'cancelled')),
  payment_method text not null default 'cod'
    check (payment_method in ('cod', 'bkash', 'nagad')),
  payment_status text not null default 'unpaid'
    check (payment_status in ('unpaid', 'paid', 'refunded')),
  subtotal numeric(12, 2) not null default 0 check (subtotal >= 0),
  delivery_charge numeric(10, 2) not null default 0 check (delivery_charge >= 0),
  discount numeric(12, 2) not null default 0 check (discount >= 0),
  total numeric(12, 2) not null default 0 check (total >= 0),
  fraud_score integer not null default 0 check (fraud_score between 0 and 100),
  prior_order_count integer not null default 0,
  prior_cancelled_count integer not null default 0,
  prior_delivered_count integer not null default 0,
  -- The app's sale id once confirmed (text: local ids are not always UUIDs).
  sale_id text,
  cancel_reason text,
  created_at timestamptz not null default now(),
  confirmed_at timestamptz,
  shipped_at timestamptz,
  delivered_at timestamptz,
  cancelled_at timestamptz,
  updated_at timestamptz not null default now()
);

create index if not exists idx_online_orders_user_created
  on public.online_orders (user_id, created_at desc);
create index if not exists idx_online_orders_phone
  on public.online_orders (customer_phone);
create index if not exists idx_online_orders_store
  on public.online_orders (store_id);

create table if not exists public.online_order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.online_orders (id) on delete cascade,
  product_id text,
  product_name text not null,
  unit_price numeric(12, 2) not null check (unit_price >= 0),
  quantity integer not null check (quantity > 0),
  line_total numeric(12, 2) not null check (line_total >= 0),
  created_at timestamptz not null default now()
);

create index if not exists idx_online_order_items_order
  on public.online_order_items (order_id);

-- ---------------------------------------------------------------------------
-- Triggers: business_id default, updated_at, status transitions
-- ---------------------------------------------------------------------------

drop trigger if exists trg_online_orders_default_business on public.online_orders;
create trigger trg_online_orders_default_business
  before insert on public.online_orders
  for each row execute function public.set_default_business_id();

-- Allowed moves: new -> confirmed | cancelled, confirmed -> shipped |
-- cancelled, shipped -> delivered | cancelled. Each move stamps its time.
-- Only status-related and payment columns may change; the order's customer,
-- items and totals are fixed once placed.
create or replace function public.online_orders_before_update()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.store_id is distinct from old.store_id
     or new.user_id is distinct from old.user_id
     or new.order_number is distinct from old.order_number
     or new.customer_phone is distinct from old.customer_phone
     or new.subtotal is distinct from old.subtotal
     or new.delivery_charge is distinct from old.delivery_charge
     or new.total is distinct from old.total
     or new.fraud_score is distinct from old.fraud_score
     or new.created_at is distinct from old.created_at then
    raise exception 'online order fields are read-only'
      using errcode = 'check_violation';
  end if;

  if new.status is distinct from old.status then
    if not (
      (old.status = 'new' and new.status in ('confirmed', 'cancelled'))
      or (old.status = 'confirmed' and new.status in ('shipped', 'cancelled'))
      or (old.status = 'shipped' and new.status in ('delivered', 'cancelled'))
    ) then
      raise exception 'invalid order status change: % -> %', old.status, new.status
        using errcode = 'check_violation';
    end if;

    case new.status
      when 'confirmed' then new.confirmed_at := now();
      when 'shipped' then new.shipped_at := now();
      when 'delivered' then new.delivered_at := now();
      when 'cancelled' then new.cancelled_at := now();
      else null;
    end case;
  end if;

  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists trg_online_orders_before_update on public.online_orders;
create trigger trg_online_orders_before_update
  before update on public.online_orders
  for each row execute function public.online_orders_before_update();

-- ---------------------------------------------------------------------------
-- RLS: the owner and the owner's staff read and update; nobody inserts or
-- deletes directly (inserts go through place_online_order).
-- ---------------------------------------------------------------------------

alter table public.online_orders enable row level security;
alter table public.online_order_items enable row level security;

drop policy if exists "online_orders_owner_select" on public.online_orders;
create policy "online_orders_owner_select" on public.online_orders
  for select to authenticated
  using (user_id = public.current_effective_owner());

drop policy if exists "online_orders_owner_update" on public.online_orders;
create policy "online_orders_owner_update" on public.online_orders
  for update to authenticated
  using (user_id = public.current_effective_owner())
  with check (user_id = public.current_effective_owner());

drop policy if exists "online_order_items_owner_select" on public.online_order_items;
create policy "online_order_items_owner_select" on public.online_order_items
  for select to authenticated
  using (exists (
    select 1 from public.online_orders o
    where o.id = online_order_items.order_id
      and o.user_id = public.current_effective_owner()
  ));

-- ---------------------------------------------------------------------------
-- Phone normalisation and fraud stats
-- ---------------------------------------------------------------------------

-- Bangladeshi mobile number as 01XXXXXXXXX, or null when it is not one.
create or replace function public.normalize_bd_phone(p_phone text)
returns text
language sql
immutable
set search_path = public
as $$
  select case
    when d ~ '^8801[3-9][0-9]{8}$' then substr(d, 3)
    when d ~ '^01[3-9][0-9]{8}$' then d
    when d ~ '^1[3-9][0-9]{8}$' then '0' || d
    else null
  end
  from (select regexp_replace(coalesce(p_phone, ''), '[^0-9]', '', 'g') as d) s
$$;

-- Earlier online orders for a phone across all stores. Security definer: it
-- must see other stores' orders, and returns only counts.
create or replace function public.online_order_fraud_stats(p_phone text)
returns table (
  prior_orders integer,
  prior_cancelled integer,
  prior_delivered integer,
  score integer
)
language sql
stable
security definer
set search_path = public
as $$
  with s as (
    select
      count(*)::int as n,
      count(*) filter (where status = 'cancelled')::int as c,
      count(*) filter (where status = 'delivered')::int as d
    from public.online_orders
    where customer_phone = public.normalize_bd_phone(p_phone)
  )
  select
    n, c, d,
    least(100, c * 25 + case when c > 0 and d = 0 then 25 else 0 end)
  from s
$$;

revoke all on function public.online_order_fraud_stats(text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- place_online_order: the storefront's only way to create an order
-- ---------------------------------------------------------------------------
--
-- p_items: [{"product_id": "<uuid>", "quantity": 2}, ...]
-- p_delivery_area: 'inside_dhaka' | 'outside_dhaka'
-- Returns {"order_id", "order_number", "total"}.
create or replace function public.place_online_order(
  p_slug text,
  p_customer_name text,
  p_customer_phone text,
  p_customer_address text,
  p_items jsonb,
  p_payment_method text default 'cod',
  p_delivery_area text default 'inside_dhaka',
  p_note text default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  v_store public.online_stores%rowtype;
  v_phone text := public.normalize_bd_phone(p_customer_phone);
  v_method text := lower(coalesce(nullif(btrim(p_payment_method), ''), 'cod'));
  v_order_id uuid := gen_random_uuid();
  v_order_number text;
  v_subtotal numeric(12, 2) := 0;
  v_delivery numeric(10, 2);
  v_stats record;
  v_item jsonb;
  v_qty integer;
  v_product record;
  v_lines jsonb := '[]'::jsonb;
begin
  select * into v_store
  from public.online_stores
  where lower(slug) = lower(btrim(coalesce(p_slug, ''))) and is_live;
  if not found then
    raise exception 'store not found' using errcode = 'no_data_found';
  end if;

  if length(btrim(coalesce(p_customer_name, ''))) = 0
     or length(btrim(coalesce(p_customer_address, ''))) = 0 then
    raise exception 'name and address are required' using errcode = 'check_violation';
  end if;
  if v_phone is null then
    raise exception 'invalid phone number' using errcode = 'check_violation';
  end if;

  if v_method not in ('cod', 'bkash', 'nagad')
     or (v_method = 'cod' and not v_store.cod_enabled)
     or (v_method = 'bkash' and not v_store.bkash_enabled)
     or (v_method = 'nagad' and not v_store.nagad_enabled) then
    raise exception 'payment method not accepted' using errcode = 'check_violation';
  end if;

  if p_items is null or jsonb_typeof(p_items) <> 'array'
     or jsonb_array_length(p_items) = 0 or jsonb_array_length(p_items) > 50 then
    raise exception 'order has no items' using errcode = 'check_violation';
  end if;

  -- Price every line from the owner's sell-online products.
  for v_item in select * from jsonb_array_elements(p_items) loop
    v_qty := coalesce((v_item ->> 'quantity')::int, 0);
    if v_qty <= 0 or v_qty > 1000 then
      raise exception 'invalid quantity' using errcode = 'check_violation';
    end if;

    select p.id::text as id, p.name, coalesce(p.sale_price, 0) as price
      into v_product
    from public.products p
    where p.id::text = (v_item ->> 'product_id')
      and p.user_id = v_store.user_id
      and coalesce(p.sell_online, false)
      -- Via jsonb so this works before and after the soft-delete migration
      -- adds products.deleted_at.
      and (to_jsonb(p) ->> 'deleted_at') is null;
    if not found then
      raise exception 'product not available: %', v_item ->> 'product_id'
        using errcode = 'no_data_found';
    end if;

    v_subtotal := v_subtotal + v_product.price * v_qty;
    v_lines := v_lines || jsonb_build_object(
      'product_id', v_product.id,
      'product_name', v_product.name,
      'unit_price', v_product.price,
      'quantity', v_qty,
      'line_total', v_product.price * v_qty);
  end loop;

  v_delivery := case when p_delivery_area = 'outside_dhaka'
    then v_store.delivery_outside_dhaka else v_store.delivery_inside_dhaka end;

  select * into v_stats from public.online_order_fraud_stats(v_phone);

  v_order_number := 'O-' || to_char(now() at time zone 'Asia/Dhaka', 'YYYYMMDD')
    || '-' || upper(substr(replace(v_order_id::text, '-', ''), 1, 6));

  insert into public.online_orders (
    id, store_id, user_id, order_number, customer_name, customer_phone,
    customer_address, note, payment_method, subtotal, delivery_charge, total,
    fraud_score, prior_order_count, prior_cancelled_count, prior_delivered_count)
  values (
    v_order_id, v_store.id, v_store.user_id, v_order_number,
    btrim(p_customer_name), v_phone, btrim(p_customer_address),
    nullif(btrim(coalesce(p_note, '')), ''), v_method,
    v_subtotal, v_delivery, v_subtotal + v_delivery,
    v_stats.score, v_stats.prior_orders, v_stats.prior_cancelled,
    v_stats.prior_delivered);

  insert into public.online_order_items (
    order_id, product_id, product_name, unit_price, quantity, line_total)
  select v_order_id, l ->> 'product_id', l ->> 'product_name',
         (l ->> 'unit_price')::numeric, (l ->> 'quantity')::int,
         (l ->> 'line_total')::numeric
  from jsonb_array_elements(v_lines) l;

  return jsonb_build_object(
    'order_id', v_order_id,
    'order_number', v_order_number,
    'total', v_subtotal + v_delivery);
end;
$$;

-- Intentionally callable by anon: it is the storefront's only way to place
-- an order (the advisor flags this; it validates every input itself).
revoke all on function public.place_online_order(text, text, text, text, jsonb, text, text, text) from public;
grant execute on function public.place_online_order(text, text, text, text, jsonb, text, text, text) to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Realtime: new and changed orders reach the owner's devices.
-- ---------------------------------------------------------------------------

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'online_orders'
  ) then
    alter publication supabase_realtime add table public.online_orders;
  end if;
end $$;

-- New-order push: create a Database Webhook in the dashboard
-- (Database -> Webhooks) on public.online_orders, event INSERT, type
-- Supabase Edge Function -> notify_new_online_order.
