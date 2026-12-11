-- In-app feedback from the "মতামত দিন" rating sheet. "ভালো" opens the Play
-- Store review flow and stores nothing here; "খারাপ" asks for a short message
-- (and an optional phone number) and inserts one row.
--
-- Clients can only insert their own rows; reading is for the dashboard /
-- service role.

create table if not exists public.app_feedback (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  shop_id uuid references public.user_business_profiles (id) on delete set null,
  rating text not null check (rating in ('good', 'bad')),
  message text not null default '' check (length(message) <= 2000),
  phone text check (phone is null or length(phone) <= 20),
  app_version text,
  created_at timestamptz not null default now()
);

create index if not exists idx_app_feedback_created
  on public.app_feedback (created_at desc);
create index if not exists idx_app_feedback_user
  on public.app_feedback (user_id);
create index if not exists idx_app_feedback_shop
  on public.app_feedback (shop_id);

alter table public.app_feedback enable row level security;

drop policy if exists app_feedback_insert_own on public.app_feedback;
create policy app_feedback_insert_own
  on public.app_feedback
  for insert
  to authenticated
  with check (user_id = (select auth.uid()));

revoke all on public.app_feedback from anon, authenticated;
grant insert on public.app_feedback to authenticated;
