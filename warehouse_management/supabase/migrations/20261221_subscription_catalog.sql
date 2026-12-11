-- Subscription catalog: plans + payment channels.
--
-- NOT APPLIED to the live project. The owner reviews and applies it.
--
-- 1. Records the two catalog tables as they already exist live (they were
--    created by hand and had no migration in the repo). `if not exists`
--    keeps this a no-op where they exist.
-- 2. Adds `footer_bn`: an optional right-aligned line under a plan card,
--    e.g. "সীমিত সময়ের জন্য".
-- 3. Renames the plans to Halkhata's own names.
--    TODO(owner): prices are unchanged (6,000 / 10,000 / 2,499) until the
--    owner sets Halkhata's own prices.
-- 4. Payment channels: the live table is empty, so nobody can buy. Fill in
--    the owner's numbers in the commented insert below.

create table if not exists public.subscription_plans (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  title_bn text not null,
  description_bn text not null,
  price_bdt numeric not null,
  original_price_bdt numeric,
  badge_bn text,
  duration_months integer,
  is_lifetime boolean not null default false,
  is_featured boolean not null default false,
  is_active boolean not null default true,
  display_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.subscription_payment_channels (
  id uuid primary key default gen_random_uuid(),
  method text not null,
  label_bn text not null,
  account_number text not null,
  instructions_bn text,
  is_active boolean not null default true,
  display_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.subscription_plans
  add column if not exists footer_bn text;

update public.subscription_plans set
  title_bn = 'বিশেষ অফার',
  description_bn = 'লাইফটাইম প্যাক: একবার কিনুন, সারাজীবন ব্যবহার করুন',
  footer_bn = 'সীমিত সময়ের জন্য',
  display_order = 1,
  updated_at = now()
where code = 'special_lifetime';

update public.subscription_plans set
  title_bn = 'লাইফটাইম প্যাক',
  description_bn = 'মোবাইল ও কম্পিউটারে সারাজীবনের হিসাব',
  display_order = 2,
  updated_at = now()
where code = 'desktop_mobile_lifetime';

update public.subscription_plans set
  title_bn = '২ বছরের প্যাক',
  description_bn = 'মোবাইল ও কম্পিউটারে ২৪ মাস',
  display_order = 3,
  updated_at = now()
where code = 'desktop_mobile_two_year';

-- TODO(owner): your numbers. Method is one of bkash / nagad / rocket.
-- insert into public.subscription_payment_channels
--   (method, label_bn, account_number, instructions_bn, display_order)
-- values
--   ('bkash', 'বিকাশ', '01XXXXXXXXX', 'বিকাশ অ্যাপ থেকে Send Money করে ট্রানজেকশন আইডি দিন।', 1),
--   ('nagad', 'নগদ',  '01XXXXXXXXX', 'নগদ অ্যাপ থেকে Send Money করে ট্রানজেকশন আইডি দিন।', 2);
