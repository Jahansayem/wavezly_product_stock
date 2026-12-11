-- F15c: "ট্রেনিং বুক করুন" requests from অ্যাপ ট্রেইনিং > প্রশিক্ষণ কল.
--
-- The app inserts one row per request; staff call the user back and move
-- the status on (requested -> scheduled -> done, or cancelled) from the
-- dashboard / admin panel with the service role.
--
-- A user may have only one open ('requested' or 'scheduled') booking.
-- Clients can insert and read their own rows only; they cannot update or
-- delete them.

create table if not exists public.training_bookings (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  shop_id uuid references public.user_business_profiles (id) on delete set null,
  phone text check (phone is null or length(phone) <= 20),
  preferred_time text check (preferred_time is null or length(preferred_time) <= 100),
  status text not null default 'requested'
    check (status in ('requested', 'scheduled', 'done', 'cancelled')),
  created_at timestamptz not null default now()
);

-- One open booking per user.
create unique index if not exists training_bookings_one_open_per_user
  on public.training_bookings (user_id)
  where status in ('requested', 'scheduled');

create index if not exists idx_training_bookings_status_created
  on public.training_bookings (status, created_at desc);
create index if not exists idx_training_bookings_shop
  on public.training_bookings (shop_id);

alter table public.training_bookings enable row level security;

drop policy if exists training_bookings_insert_own on public.training_bookings;
create policy training_bookings_insert_own
  on public.training_bookings
  for insert
  to authenticated
  with check (user_id = (select auth.uid()) and status = 'requested');

drop policy if exists training_bookings_select_own on public.training_bookings;
create policy training_bookings_select_own
  on public.training_bookings
  for select
  to authenticated
  using (user_id = (select auth.uid()));

-- Supabase's default grants include TRUNCATE, TRIGGER and REFERENCES, and
-- RLS does not stop TRUNCATE, so drop everything and grant only what the
-- app needs.
revoke all on public.training_bookings from anon, authenticated;
grant select, insert on public.training_bookings to authenticated;
