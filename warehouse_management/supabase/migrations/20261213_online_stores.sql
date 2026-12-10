-- Online store (অনলাইন শপ) settings. One row per owner: the store's public
-- link (slug.halkhata.shop), branding, delivery charges, accepted payment
-- methods and whether the store is live.
--
-- Server-only: the app reads and writes this table directly (no SQLite copy),
-- so it is not listed in the app's sync tables.

create table if not exists public.online_stores (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references auth.users (id) on delete cascade,
  slug text not null unique
    check (slug ~ '^[a-z0-9][a-z0-9-]{1,28}[a-z0-9]$'),
  name text not null check (length(btrim(name)) > 0),
  description text,
  phone text,
  address text,
  facebook_url text,
  logo_url text,
  cover_url text,
  delivery_inside_dhaka numeric(10, 2) not null default 60
    check (delivery_inside_dhaka >= 0),
  delivery_outside_dhaka numeric(10, 2) not null default 120
    check (delivery_outside_dhaka >= 0),
  cod_enabled boolean not null default true,
  bkash_enabled boolean not null default false,
  nagad_enabled boolean not null default false,
  is_live boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists idx_online_stores_slug_lower
  on public.online_stores (lower(slug));

create or replace function public.online_stores_touch_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists trg_online_stores_updated_at on public.online_stores;
create trigger trg_online_stores_updated_at
  before update on public.online_stores
  for each row execute function public.online_stores_touch_updated_at();

alter table public.online_stores enable row level security;

drop policy if exists "online_stores_owner_select" on public.online_stores;
create policy "online_stores_owner_select" on public.online_stores
  for select to authenticated using (user_id = auth.uid());

drop policy if exists "online_stores_public_select_live" on public.online_stores;
create policy "online_stores_public_select_live" on public.online_stores
  for select to anon, authenticated using (is_live);

drop policy if exists "online_stores_owner_insert" on public.online_stores;
create policy "online_stores_owner_insert" on public.online_stores
  for insert to authenticated with check (user_id = auth.uid());

drop policy if exists "online_stores_owner_update" on public.online_stores;
create policy "online_stores_owner_update" on public.online_stores
  for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists "online_stores_owner_delete" on public.online_stores;
create policy "online_stores_owner_delete" on public.online_stores
  for delete to authenticated using (user_id = auth.uid());

-- Whether a store link can be used by the calling user: valid format, not a
-- reserved name, and not taken by another user's store (the caller's own
-- current slug counts as available). Security definer so it can see stores
-- that are not live.
create or replace function public.is_store_slug_available(p_slug text)
returns boolean
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_slug text := lower(btrim(coalesce(p_slug, '')));
begin
  if v_slug !~ '^[a-z0-9][a-z0-9-]{1,28}[a-z0-9]$' then
    return false;
  end if;
  if v_slug = any (array[
    'www', 'admin', 'api', 'app', 'shop', 'store', 'halkhata', 'mail',
    'help', 'support', 'dashboard', 'login', 'static', 'cdn'
  ]) then
    return false;
  end if;
  return not exists (
    select 1 from public.online_stores s
    where lower(s.slug) = v_slug
      and s.user_id is distinct from auth.uid()
  );
end;
$$;

revoke all on function public.is_store_slug_available(text) from public;
revoke execute on function public.is_store_slug_available(text) from anon;
grant execute on function public.is_store_slug_available(text) to authenticated;

-- Store logo and cover images. Public bucket: the storefront shows them, so
-- reading needs no policy. Writes are limited to the user's own folder
-- ({user_id}/logo_... or cover_...).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'store-assets',
  'store-assets',
  true,
  5242880,
  array['image/jpeg', 'image/jpg', 'image/png', 'image/webp']
)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Users can read their store assets" on storage.objects;
create policy "Users can read their store assets"
  on storage.objects for select
  to authenticated
  using (
    bucket_id = 'store-assets'
    and (auth.uid())::text = (storage.foldername(name))[1]
  );

drop policy if exists "Users can upload store assets" on storage.objects;
create policy "Users can upload store assets"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'store-assets'
    and (auth.uid())::text = (storage.foldername(name))[1]
  );

drop policy if exists "Users can update their store assets" on storage.objects;
create policy "Users can update their store assets"
  on storage.objects for update
  to authenticated
  using (
    bucket_id = 'store-assets'
    and (auth.uid())::text = (storage.foldername(name))[1]
  );

drop policy if exists "Users can delete their store assets" on storage.objects;
create policy "Users can delete their store assets"
  on storage.objects for delete
  to authenticated
  using (
    bucket_id = 'store-assets'
    and (auth.uid())::text = (storage.foldername(name))[1]
  );
