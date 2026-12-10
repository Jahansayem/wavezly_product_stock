-- Marketing SMS (মার্কেটিং): server-side SMS credits, send log and SMS packs.
--
-- These tables are server-only. They are not part of the app's offline sync:
-- the balance must be exact and sending needs the network anyway. The app
-- reads them directly; every write goes through the send_sms edge function
-- (service role) or the security-definer functions below.
--
-- Credits belong to the effective owner: an OWNER's own id, or a STAFF
-- member's profiles.owner_id (public.current_effective_owner()).

-- ---------------------------------------------------------------------------
-- 1. Credit balance
-- ---------------------------------------------------------------------------

create table if not exists public.sms_credits (
  owner_id uuid primary key references auth.users (id) on delete cascade,
  -- New owners start with 10 free SMS.
  balance integer not null default 10 check (balance >= 0),
  -- Voice-message minutes: shown in the app, voice sending is not built yet.
  minutes_balance integer not null default 0 check (minutes_balance >= 0),
  updated_at timestamptz not null default now()
);

alter table public.sms_credits enable row level security;

drop policy if exists "sms_credits_owner_select" on public.sms_credits;
create policy "sms_credits_owner_select" on public.sms_credits
  for select
  using (owner_id = public.current_effective_owner());

-- ---------------------------------------------------------------------------
-- 2. Send log (ম্যাসেজ হিস্টোরি)
-- ---------------------------------------------------------------------------

create table if not exists public.sms_logs (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users (id) on delete cascade,
  sent_by uuid references auth.users (id) on delete set null,
  kind text not null check (kind in ('marketing', 'receipt', 'due')),
  recipient_phone text not null,
  recipient_name text,
  message text not null,
  segments integer not null check (segments > 0),
  encoding text not null check (encoding in ('gsm', 'unicode')),
  status text not null check (status in ('sent', 'failed')),
  provider_code text,
  error text,
  batch_id uuid not null,
  sale_id text,
  created_at timestamptz not null default now()
);

create index if not exists idx_sms_logs_owner_created
  on public.sms_logs (owner_id, created_at desc);

alter table public.sms_logs enable row level security;

drop policy if exists "sms_logs_owner_select" on public.sms_logs;
create policy "sms_logs_owner_select" on public.sms_logs
  for select
  using (owner_id = public.current_effective_owner());

-- ---------------------------------------------------------------------------
-- 3. SMS packs and purchase requests (manual bKash/Nagad payment, admin
--    approval in the Laravel admin)
-- ---------------------------------------------------------------------------

create table if not exists public.sms_packs (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  title_bn text not null,
  sms_count integer not null check (sms_count > 0),
  price_bdt numeric(10, 2) not null check (price_bdt >= 0),
  is_active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

alter table public.sms_packs enable row level security;

drop policy if exists "sms_packs_read_active" on public.sms_packs;
create policy "sms_packs_read_active" on public.sms_packs
  for select
  to authenticated
  using (is_active);

-- Placeholder prices: confirm before launch.
insert into public.sms_packs (code, title_bn, sms_count, price_bdt, sort_order)
values
  ('sms_100', '১০০ এসএমএস', 100, 50, 1),
  ('sms_500', '৫০০ এসএমএস', 500, 225, 2),
  ('sms_1000', '১০০০ এসএমএস', 1000, 400, 3)
on conflict (code) do nothing;

create table if not exists public.sms_pack_requests (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users (id) on delete cascade,
  submitted_by uuid not null references auth.users (id) on delete cascade,
  pack_id uuid not null references public.sms_packs (id),
  channel_id uuid not null,
  pack_title_bn text not null,
  sms_count integer not null check (sms_count > 0),
  amount_bdt numeric(10, 2) not null,
  transaction_id text not null check (length(trim(transaction_id)) > 0),
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected')),
  note text,
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);

-- The payment channels table is managed outside this repo's migrations; link
-- to it when it exists.
do $$
begin
  if to_regclass('public.subscription_payment_channels') is not null
     and not exists (
       select 1 from pg_constraint
       where conname = 'sms_pack_requests_channel_id_fkey'
     ) then
    alter table public.sms_pack_requests
      add constraint sms_pack_requests_channel_id_fkey
      foreign key (channel_id) references public.subscription_payment_channels (id);
  end if;
end $$;

create index if not exists idx_sms_pack_requests_owner_created
  on public.sms_pack_requests (owner_id, created_at desc);

create index if not exists idx_sms_pack_requests_status
  on public.sms_pack_requests (status, created_at);

-- One pending request per owner at a time.
create unique index if not exists uq_sms_pack_requests_one_pending
  on public.sms_pack_requests (owner_id) where status = 'pending';

alter table public.sms_pack_requests enable row level security;

drop policy if exists "sms_pack_requests_owner_select" on public.sms_pack_requests;
create policy "sms_pack_requests_owner_select" on public.sms_pack_requests
  for select
  using (owner_id = public.current_effective_owner());

drop policy if exists "sms_pack_requests_owner_insert" on public.sms_pack_requests;
create policy "sms_pack_requests_owner_insert" on public.sms_pack_requests
  for insert
  with check (
    owner_id = public.current_effective_owner()
    and submitted_by = auth.uid()
    and status = 'pending'
    and reviewed_at is null
  );

-- The client cannot be trusted with the count or price: copy them from the
-- pack on insert.
create or replace function public.sms_pack_requests_fill_from_pack()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_pack public.sms_packs%rowtype;
begin
  select * into v_pack from public.sms_packs where id = new.pack_id and is_active;
  if not found then
    raise exception 'SMS pack not available';
  end if;
  new.pack_title_bn := v_pack.title_bn;
  new.sms_count := v_pack.sms_count;
  new.amount_bdt := v_pack.price_bdt;
  new.transaction_id := trim(new.transaction_id);
  return new;
end;
$$;

drop trigger if exists trg_sms_pack_requests_fill on public.sms_pack_requests;
create trigger trg_sms_pack_requests_fill
  before insert on public.sms_pack_requests
  for each row execute function public.sms_pack_requests_fill_from_pack();

-- ---------------------------------------------------------------------------
-- 4. Credit functions (service role only)
-- ---------------------------------------------------------------------------

-- Takes p_count credits if the balance allows it. Returns the new balance,
-- or -1 when the balance is too low (nothing is taken). Creates the owner's
-- row with the free starting balance on first use.
create or replace function public.consume_sms_credits(p_owner uuid, p_count integer)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_balance integer;
begin
  if p_count is null or p_count <= 0 then
    raise exception 'p_count must be positive';
  end if;

  insert into public.sms_credits (owner_id) values (p_owner)
  on conflict (owner_id) do nothing;

  update public.sms_credits
     set balance = balance - p_count,
         updated_at = now()
   where owner_id = p_owner
     and balance >= p_count
  returning balance into v_balance;

  return coalesce(v_balance, -1);
end;
$$;

create or replace function public.refund_sms_credits(p_owner uuid, p_count integer)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_balance integer;
begin
  if p_count is null or p_count <= 0 then
    select balance into v_balance from public.sms_credits where owner_id = p_owner;
    return coalesce(v_balance, 0);
  end if;

  insert into public.sms_credits (owner_id, balance) values (p_owner, 10 + p_count)
  on conflict (owner_id) do update
    set balance = public.sms_credits.balance + p_count,
        updated_at = now()
  returning balance into v_balance;

  return v_balance;
end;
$$;

create or replace function public.approve_sms_pack_request(p_request uuid)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_req public.sms_pack_requests%rowtype;
  v_balance integer;
begin
  select * into v_req
    from public.sms_pack_requests
   where id = p_request
   for update;

  if not found then
    raise exception 'SMS pack request not found';
  end if;
  if v_req.status <> 'pending' then
    raise exception 'SMS pack request is already %', v_req.status;
  end if;

  update public.sms_pack_requests
     set status = 'approved', reviewed_at = now()
   where id = p_request;

  insert into public.sms_credits (owner_id, balance)
  values (v_req.owner_id, 10 + v_req.sms_count)
  on conflict (owner_id) do update
    set balance = public.sms_credits.balance + v_req.sms_count,
        updated_at = now()
  returning balance into v_balance;

  return v_balance;
end;
$$;

create or replace function public.reject_sms_pack_request(p_request uuid, p_note text default null)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.sms_pack_requests
     set status = 'rejected', reviewed_at = now(), note = p_note
   where id = p_request
     and status = 'pending';

  if not found then
    raise exception 'SMS pack request not found or not pending';
  end if;
end;
$$;

revoke all on function public.consume_sms_credits(uuid, integer) from public, anon, authenticated;
revoke all on function public.refund_sms_credits(uuid, integer) from public, anon, authenticated;
revoke all on function public.approve_sms_pack_request(uuid) from public, anon, authenticated;
revoke all on function public.reject_sms_pack_request(uuid, text) from public, anon, authenticated;
grant execute on function public.consume_sms_credits(uuid, integer) to service_role;
grant execute on function public.refund_sms_credits(uuid, integer) to service_role;
grant execute on function public.approve_sms_pack_request(uuid) to service_role;
grant execute on function public.reject_sms_pack_request(uuid, text) to service_role;
revoke all on function public.sms_pack_requests_fill_from_pack() from public, anon, authenticated;
