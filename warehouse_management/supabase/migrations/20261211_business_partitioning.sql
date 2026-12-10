-- Multi-shop support (দোকান পরিবর্তন) and app reset (অ্যাপ রিসেট).
--
-- 1. A user can own several shops: user_business_profiles loses its
--    one-row-per-user constraint.
-- 2. Every synced, user-owned table gets business_id (the shop the row
--    belongs to). Existing rows are backfilled to the user's first shop.
--    The app pulls only the active shop's rows and keeps one local SQLite
--    file per shop. A trigger fills business_id for rows written by older
--    app builds.
-- 3. Those tables also get reset_at. reset_business_data() stamps it on all
--    of a shop's rows: a soft delete that every device of the shop applies
--    on its next pull, while support can still recover the data.
--
-- Safe to run more than once. Tables that do not exist yet (e.g. warranties,
-- sale_returns before their own migrations) are skipped; re-run this file
-- after adding them.
--
-- Ship order: run this BEFORE the app build that uses it is released. The
-- app probes for the columns and falls back to unpartitioned sync if they
-- are missing, so running it later is safe but shops stay merged until then.

-- ---------------------------------------------------------------------------
-- 1. Several shops per user
-- ---------------------------------------------------------------------------

alter table public.user_business_profiles
  drop constraint if exists user_business_profiles_user_id_key;

alter table public.user_business_profiles
  alter column created_at set default now();

create index if not exists idx_user_business_profiles_user_created
  on public.user_business_profiles (user_id, created_at);

-- Staff see their owner's shops (read only).
drop policy if exists "Staff can view owner business profiles"
  on public.user_business_profiles;
create policy "Staff can view owner business profiles"
  on public.user_business_profiles
  for select using (user_id = public.current_effective_owner());

-- The user's first shop: where legacy rows (no business_id) belong.
create or replace function public.primary_business_id(p_user_id uuid)
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select id
  from public.user_business_profiles
  where user_id = p_user_id
  order by created_at asc, id asc
  limit 1
$$;

revoke all on function public.primary_business_id(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. business_id + reset_at on every shop-scoped table
-- ---------------------------------------------------------------------------

create or replace function public.set_default_business_id()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.business_id is null and new.user_id is not null then
    new.business_id := public.primary_business_id(new.user_id);
  end if;
  return new;
end;
$$;

do $$
declare
  t text;
  shop_tables text[] := array[
    'products', 'stock_movements', 'product_groups', 'locations',
    'customers', 'customer_transactions', 'purchases', 'sales',
    'warranties', 'cashbox_transactions', 'expense_categories', 'expenses',
    'sale_returns', 'payment_qr'
  ];
begin
  foreach t in array shop_tables loop
    if to_regclass('public.' || t) is null then
      raise notice 'business partitioning: table % not found, skipped', t;
      continue;
    end if;

    execute format(
      'alter table public.%I
         add column if not exists business_id uuid
           references public.user_business_profiles(id) on delete set null,
         add column if not exists reset_at timestamptz',
      t);

    -- Backfill: legacy rows belong to the owner's first shop. User triggers
    -- are off meanwhile: customer_transactions' trg_update_customer_due
    -- would overwrite customers.total_due with whichever row ran last, and
    -- updated_at triggers would make every device re-pull everything.
    execute format('alter table public.%I disable trigger user', t);
    execute format(
      'update public.%I
          set business_id = public.primary_business_id(user_id)
        where business_id is null and user_id is not null',
      t);
    execute format('alter table public.%I enable trigger user', t);

    execute format(
      'create index if not exists %I on public.%I (business_id)',
      'idx_' || t || '_business', t);

    execute format(
      'drop trigger if exists %I on public.%I',
      'trg_' || t || '_default_business', t);
    execute format(
      'create trigger %I before insert on public.%I
         for each row execute function public.set_default_business_id()',
      'trg_' || t || '_default_business', t);
  end loop;
end $$;

-- Child tables follow their parent; they only need reset_at so a reset can
-- mark them too.
do $$
declare
  t text;
begin
  foreach t in array array['sale_items', 'purchase_items'] loop
    if to_regclass('public.' || t) is not null then
      execute format(
        'alter table public.%I add column if not exists reset_at timestamptz',
        t);
    end if;
  end loop;
end $$;

-- ---------------------------------------------------------------------------
-- 3. অ্যাপ রিসেট
-- ---------------------------------------------------------------------------

-- Soft-deletes every row of one shop. Only the shop's owner may call it.
-- Tables with updated_at get it bumped so incremental pulls see the change.
create or replace function public.reset_business_data(p_business_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_owner uuid;
  v_now timestamptz := now();
  v_is_primary boolean;
  t text;
  v_count bigint;
  v_total bigint := 0;
  v_has_updated_at boolean;
  shop_tables text[] := array[
    'products', 'stock_movements', 'product_groups', 'locations',
    'customers', 'customer_transactions', 'purchases', 'sales',
    'warranties', 'cashbox_transactions', 'expense_categories', 'expenses',
    'sale_returns', 'payment_qr'
  ];
begin
  select user_id into v_owner
  from public.user_business_profiles
  where id = p_business_id;

  if v_owner is null or v_owner <> auth.uid() then
    raise exception 'not allowed' using errcode = '42501';
  end if;

  v_is_primary := public.primary_business_id(v_owner) = p_business_id;

  -- Children first, through their parents.
  if to_regclass('public.sale_items') is not null then
    update public.sale_items si set reset_at = v_now
      from public.sales s
     where si.sale_id = s.id
       and s.user_id = v_owner
       and (s.business_id = p_business_id
            or (v_is_primary and s.business_id is null))
       and si.reset_at is null;
  end if;
  if to_regclass('public.purchase_items') is not null then
    update public.purchase_items pi set reset_at = v_now
      from public.purchases p
     where pi.purchase_id = p.id
       and p.user_id = v_owner
       and (p.business_id = p_business_id
            or (v_is_primary and p.business_id is null))
       and pi.reset_at is null;
  end if;

  foreach t in array shop_tables loop
    if to_regclass('public.' || t) is null then
      continue;
    end if;
    select exists (
      select 1 from information_schema.columns
       where table_schema = 'public' and table_name = t
         and column_name = 'updated_at'
    ) into v_has_updated_at;

    execute format(
      'update public.%I
          set reset_at = $1 %s
        where user_id = $2
          and (business_id = $3 or ($4 and business_id is null))
          and reset_at is null',
      t,
      case when v_has_updated_at then ', updated_at = $1' else '' end)
    using v_now, v_owner, p_business_id, v_is_primary;
    get diagnostics v_count = row_count;
    v_total := v_total + v_count;
  end loop;

  return jsonb_build_object('reset_at', v_now, 'rows', v_total);
end;
$$;

revoke all on function public.reset_business_data(uuid) from public;
grant execute on function public.reset_business_data(uuid) to authenticated;
