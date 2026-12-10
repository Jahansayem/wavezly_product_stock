-- Staff sub-roles and per-feature permissions.
-- profiles.role stays OWNER/STAFF (the RLS policies key off it); the
-- shop-level job title lives in staff_role and the allowed features in
-- permissions ({"sell": true, "purchase": false, ...}).

alter table public.profiles
  add column if not exists staff_role text,
  add column if not exists permissions jsonb not null default '{}'::jsonb;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'profiles_staff_role_check'
      and conrelid = 'public.profiles'::regclass
  ) then
    alter table public.profiles
      add constraint profiles_staff_role_check
      check (staff_role is null or staff_role in ('MANAGER', 'SALESMAN', 'CASHIER'));
  end if;
end $$;

comment on column public.profiles.staff_role is 'MANAGER / SALESMAN / CASHIER for STAFF rows, null for OWNER';
comment on column public.profiles.permissions is 'Feature flags for STAFF: sell, purchase, due_book, expense, stock, reports, cashbox, settings';

-- New auth users get an OWNER profile, except accounts the create_staff
-- edge function makes: their metadata carries role STAFF and the owner_id.
create or replace function public.create_profile_for_new_user()
returns trigger as $$
declare
  meta jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  meta_owner uuid;
begin
  if meta->>'role' = 'STAFF' and nullif(meta->>'owner_id', '') is not null then
    meta_owner := (meta->>'owner_id')::uuid;
    insert into public.profiles (id, name, phone, role, owner_id, is_active, staff_role, permissions)
    values (
      new.id,
      coalesce(meta->>'name', new.email, 'User'),
      meta->>'phone',
      'STAFF',
      meta_owner,
      true,
      nullif(meta->>'staff_role', ''),
      coalesce(meta->'permissions', '{}'::jsonb)
    )
    on conflict (id) do nothing;
  else
    insert into public.profiles (id, name, phone, role, owner_id, is_active)
    values (
      new.id,
      coalesce(meta->>'name', new.email, 'User'),
      meta->>'phone',
      'OWNER',
      null,
      true
    )
    on conflict (id) do nothing;
  end if;

  return new;
end;
$$ language plpgsql security definer set search_path = public;

-- A staff member may edit their own name/phone/photo, but not their own
-- access: role, owner, active flag, job title or permissions.
create or replace function public.guard_staff_self_access()
returns trigger as $$
begin
  if auth.uid() is not null
     and auth.uid() = old.id
     and old.role = 'STAFF'
     and (
       new.role is distinct from old.role
       or new.owner_id is distinct from old.owner_id
       or new.is_active is distinct from old.is_active
       or new.staff_role is distinct from old.staff_role
       or new.permissions is distinct from old.permissions
     ) then
    raise exception 'Staff cannot change their own access';
  end if;
  return new;
end;
$$ language plpgsql security definer set search_path = public;

drop trigger if exists guard_staff_self_access on public.profiles;
create trigger guard_staff_self_access
  before update on public.profiles
  for each row execute function public.guard_staff_self_access();
