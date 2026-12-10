-- Soft delete (রিসাইকেল বিন).
--
-- Deleting a customer, due transaction, sale, purchase or product in the app
-- now stamps deleted_at / deleted_by instead of removing the row. The row
-- stays restorable for 30 days, then purge_soft_deleted() removes it.
--
-- RLS: the owner SELECT policies deliberately still return deleted rows. The
-- app pulls them so the recycle bin works on a reinstalled or second device,
-- and every list, dashboard and report query in the app filters
-- `deleted_at is null` itself. Hiding them in RLS would make restore
-- impossible after a reinstall.
--
-- Run this before (or together with) shipping the app build that writes
-- deleted_at; until then the app's soft-delete updates fail to push and stay
-- queued locally.

-- ---------------------------------------------------------------------------
-- 1. Columns and indexes
-- ---------------------------------------------------------------------------

alter table public.customers
  add column if not exists deleted_at timestamptz,
  add column if not exists deleted_by uuid;
alter table public.customer_transactions
  add column if not exists deleted_at timestamptz,
  add column if not exists deleted_by uuid;
alter table public.sales
  add column if not exists deleted_at timestamptz,
  add column if not exists deleted_by uuid,
  add column if not exists updated_at timestamptz default now();
alter table public.purchases
  add column if not exists deleted_at timestamptz,
  add column if not exists deleted_by uuid;
alter table public.products
  add column if not exists deleted_at timestamptz,
  add column if not exists deleted_by uuid;

create index if not exists idx_customers_deleted
  on public.customers (user_id, deleted_at);
create index if not exists idx_customer_transactions_deleted
  on public.customer_transactions (user_id, deleted_at);
create index if not exists idx_sales_deleted
  on public.sales (user_id, deleted_at);
create index if not exists idx_purchases_deleted
  on public.purchases (user_id, deleted_at);
create index if not exists idx_products_deleted
  on public.products (user_id, deleted_at);

-- ---------------------------------------------------------------------------
-- 2. Owner UPDATE / DELETE policies that were missing
--    (sales_migration.sql and purchase_migration.sql only had SELECT/INSERT).
-- ---------------------------------------------------------------------------

drop policy if exists "sales_owner_update" on public.sales;
create policy "sales_owner_update" on public.sales
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists "sales_owner_delete" on public.sales;
create policy "sales_owner_delete" on public.sales
  for delete using (user_id = auth.uid());

drop policy if exists "sale_items_owner_delete" on public.sale_items;
create policy "sale_items_owner_delete" on public.sale_items
  for delete using (
    exists (select 1 from public.sales s
            where s.id = sale_items.sale_id and s.user_id = auth.uid())
  );

drop policy if exists "purchases_owner_update" on public.purchases;
create policy "purchases_owner_update" on public.purchases
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists "purchases_owner_delete" on public.purchases;
create policy "purchases_owner_delete" on public.purchases
  for delete using (user_id = auth.uid());

drop policy if exists "purchase_items_owner_delete" on public.purchase_items;
create policy "purchase_items_owner_delete" on public.purchase_items
  for delete using (
    exists (select 1 from public.purchases p
            where p.id = purchase_items.purchase_id and p.user_id = auth.uid())
  );

-- ---------------------------------------------------------------------------
-- 3. Customer balance: recompute from live (not deleted) transactions on
--    insert, update and delete. Replaces the "latest balance" trigger from
--    customers_setup_complete.sql, which ignored deletes.
-- ---------------------------------------------------------------------------

create or replace function public.update_customer_due_balance()
returns trigger
language plpgsql
as $$
declare
  cid uuid := coalesce(new.customer_id, old.customer_id);
  due numeric;
begin
  select coalesce(sum(case when upper(transaction_type) = 'GIVEN' then amount else 0 end), 0)
       - coalesce(sum(case when upper(transaction_type) = 'RECEIVED' then amount else 0 end), 0)
    into due
    from public.customer_transactions
   where customer_id = cid
     and deleted_at is null;

  update public.customers
     set total_due = due,
         is_paid = (due <= 0),
         last_transaction_date = coalesce(
           (select max(transaction_date) from public.customer_transactions
             where customer_id = cid and deleted_at is null),
           last_transaction_date),
         updated_at = now()
   where id = cid;

  return coalesce(new, old);
end;
$$;

drop trigger if exists trg_update_customer_due on public.customer_transactions;
create trigger trg_update_customer_due
  after insert or update or delete on public.customer_transactions
  for each row
  execute function public.update_customer_due_balance();

-- ---------------------------------------------------------------------------
-- 4. Purge: hard-delete the caller's rows that have been in the recycle bin
--    longer than the retention. Children first; items cascade from their
--    sale or purchase, transactions from their customer.
-- ---------------------------------------------------------------------------

create or replace function public.purge_soft_deleted(
  retention interval default interval '30 days'
)
returns integer
language plpgsql
security invoker
set search_path = public
as $$
declare
  cutoff timestamptz := now() - retention;
  n integer := 0;
  c integer;
begin
  delete from public.customer_transactions
   where user_id = auth.uid() and deleted_at < cutoff;
  get diagnostics c = row_count; n := n + c;

  delete from public.sales
   where user_id = auth.uid() and deleted_at < cutoff;
  get diagnostics c = row_count; n := n + c;

  delete from public.purchases
   where user_id = auth.uid() and deleted_at < cutoff;
  get diagnostics c = row_count; n := n + c;

  delete from public.customers
   where user_id = auth.uid() and deleted_at < cutoff;
  get diagnostics c = row_count; n := n + c;

  -- purchase_items.product_id is ON DELETE RESTRICT in purchase_migration.sql;
  -- skip products still referenced so one row cannot abort the whole purge.
  delete from public.products pr
   where pr.user_id = auth.uid() and pr.deleted_at < cutoff
     and not exists (select 1 from public.purchase_items pi
                      where pi.product_id = pr.id);
  get diagnostics c = row_count; n := n + c;

  return n;
end;
$$;

grant execute on function public.purge_soft_deleted(interval) to authenticated;
