-- Partner services (বাড়তি আয় tab): the service rows shown on the Extra
-- Income screen. Partners are added, reordered or hidden here without an app
-- release. A row with an empty url shows "শীঘ্রই আসছে" in the app; a row with
-- a url opens it in the in-app browser.
--
-- Server-only: the app reads this table directly (no SQLite copy), so it is
-- not listed in the app's sync tables. Rows are managed from the dashboard or
-- with the service role; the app has read access only.

create table if not exists public.partner_services (
  id uuid primary key default gen_random_uuid(),
  title text not null check (length(btrim(title)) > 0),
  description text not null default '',
  -- Material icon key understood by the app (e.g. local_shipping, bolt).
  icon text not null default 'storefront',
  url text,
  active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_partner_services_active_order
  on public.partner_services (sort_order)
  where active;

create or replace function public.partner_services_touch_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists trg_partner_services_updated_at on public.partner_services;
create trigger trg_partner_services_updated_at
  before update on public.partner_services
  for each row execute function public.partner_services_touch_updated_at();

alter table public.partner_services enable row level security;

drop policy if exists partner_services_read_active on public.partner_services;
create policy partner_services_read_active
  on public.partner_services
  for select
  to anon, authenticated
  using (active);

-- Seed the four services of the design. No partner is integrated yet, so the
-- url is empty and every row shows "শীঘ্রই আসছে".
insert into public.partner_services (title, description, icon, url, sort_order)
select v.title, v.description, v.icon, null, v.sort_order
from (values
  ('বিদেশ থেকে কম দামে পণ্য আনুন',
   'সরাসরি পাইকারি দরে মানসম্মত পণ্য অর্ডার করুন',
   'local_shipping', 10),
  ('বিনা পুঁজিতে প্রোডাক্ট বিক্রি করুন, কমিশন উপার্জন করুন',
   'ক্রেতার অর্ডারে ঘরে বসেই নিশ্চিত কমিশন পান',
   'storefront', 20),
  ('মোবাইল রিচার্জ ও বিল পেমেন্ট',
   'সব অপারেটরে রিচার্জ ও বিদ্যুৎ-গ্যাস বিল পরিশোধ করুন',
   'bolt', 30),
  ('ডাক্তার দেখাতে এপয়েন্টমেন্ট নিন',
   'অভিজ্ঞ ডাক্তারের সাথে অনলাইনে বা সরাসরি সিরিয়াল দিন',
   'medical_services', 40)
) as v(title, description, icon, sort_order)
where not exists (select 1 from public.partner_services);
