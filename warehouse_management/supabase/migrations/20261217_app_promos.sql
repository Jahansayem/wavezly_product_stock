-- Launch promo popup (PopupCoordinator / PromoDialog). The app shows the
-- newest active row once per id, at most one popup per launch, and only after
-- Home has loaded. No row means no dialog.
--
-- Server-only: rows are managed from the dashboard or with the service role;
-- clients can only read active rows.
--
-- cta_url: an external http(s) URL, or an in-app route as halkhata://<route>
-- (routes the app knows: products, due, subscription, training, settings).
-- min_app_version: semver like '1.1.6'; older app versions skip the row.

create table if not exists public.app_promos (
  id uuid primary key default gen_random_uuid(),
  image_url text,
  title text not null check (length(btrim(title)) > 0),
  body text not null default '',
  cta_label text,
  cta_url text,
  starts_at timestamptz not null default now(),
  ends_at timestamptz,
  active boolean not null default true,
  min_app_version text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at is null or ends_at > starts_at)
);

create index if not exists idx_app_promos_active_starts
  on public.app_promos (starts_at desc)
  where active;

create or replace function public.app_promos_touch_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists trg_app_promos_updated_at on public.app_promos;
create trigger trg_app_promos_updated_at
  before update on public.app_promos
  for each row execute function public.app_promos_touch_updated_at();

alter table public.app_promos enable row level security;

-- Read: signed-in users, active rows only. No write policies, so clients
-- cannot write; the service role bypasses RLS.
drop policy if exists app_promos_read_active on public.app_promos;
create policy app_promos_read_active
  on public.app_promos
  for select
  to authenticated
  using (active);

-- Default grants include TRUNCATE, which RLS does not stop: grant only SELECT.
revoke all on public.app_promos from anon, authenticated;
grant select on public.app_promos to authenticated;
