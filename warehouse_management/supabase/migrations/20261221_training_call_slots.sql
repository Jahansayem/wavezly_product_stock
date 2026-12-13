-- Training-call slot booking ("যোগাযোগ করুন › স্লট বুক করুন" on Home and
-- অ্যাপ ট্রেইনিং › প্রশিক্ষণ কল).
--
-- Builds on 20261220_training_bookings.sql:
--   * training_call_slots: the weekly time windows the team takes calls in,
--     with how many calls fit in each. Edited from the admin panel.
--   * training_bookings gains the picked date/window, a note, and the fields
--     the admin panel sets (call time, admin note, who handled it).
--   * RPCs the app calls: training_slot_availability, book_training_slot,
--     cancel_my_training_booking. They run as definer so the capacity check
--     sees every user's bookings, and so users still cannot update rows.
--
-- All dates and times are Asia/Dhaka.

-- ---------------------------------------------------------------------------
-- Slots
-- ---------------------------------------------------------------------------
create table if not exists public.training_call_slots (
  id uuid primary key default gen_random_uuid(),
  -- 0 = Sunday … 6 = Saturday (extract(dow)).
  weekday smallint not null check (weekday between 0 and 6),
  start_time time not null,
  end_time time not null,
  capacity smallint not null default 3 check (capacity between 1 and 100),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint training_call_slots_window check (end_time > start_time),
  constraint training_call_slots_unique unique (weekday, start_time)
);

alter table public.training_call_slots enable row level security;

drop policy if exists training_call_slots_read on public.training_call_slots;
create policy training_call_slots_read
  on public.training_call_slots
  for select
  to authenticated
  using (is_active);

revoke all on public.training_call_slots from anon, authenticated;
grant select on public.training_call_slots to authenticated;

-- Default week: Saturday–Thursday (Friday off), four 2-hour windows,
-- 3 calls each. Only seeded when the table is empty.
insert into public.training_call_slots (weekday, start_time, end_time, capacity)
select d, w.s, w.e, 3
from unnest(array[0, 1, 2, 3, 4, 6]) as d
cross join (values
  (time '10:00', time '12:00'),
  (time '12:00', time '14:00'),
  (time '15:00', time '17:00'),
  (time '18:00', time '20:00')
) as w(s, e)
where not exists (select 1 from public.training_call_slots);

-- ---------------------------------------------------------------------------
-- Bookings: slot and admin fields
-- ---------------------------------------------------------------------------
alter table public.training_bookings
  add column if not exists slot_id uuid
    references public.training_call_slots (id) on delete set null,
  add column if not exists slot_date date,
  add column if not exists slot_start time,
  add column if not exists slot_end time,
  add column if not exists note text,
  add column if not exists scheduled_at timestamptz,
  add column if not exists admin_note text,
  add column if not exists handled_by text,
  add column if not exists cancelled_by text,
  add column if not exists updated_at timestamptz not null default now();

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'training_bookings_note_len'
  ) then
    alter table public.training_bookings
      add constraint training_bookings_note_len
        check (note is null or length(note) <= 300),
      add constraint training_bookings_admin_note_len
        check (admin_note is null or length(admin_note) <= 1000),
      add constraint training_bookings_cancelled_by
        check (cancelled_by is null or cancelled_by in ('user', 'admin'));
  end if;
end $$;

create index if not exists idx_training_bookings_slot
  on public.training_bookings (slot_date, slot_id)
  where status in ('requested', 'scheduled');

-- ---------------------------------------------------------------------------
-- RPC: free places per slot for the next p_days days (today included).
-- ---------------------------------------------------------------------------
create or replace function public.training_slot_availability(p_days int default 7)
returns table (
  slot_date date,
  slot_id uuid,
  start_time time,
  end_time time,
  capacity int,
  booked int
)
language sql
stable
security definer
set search_path = public
as $$
  with today as (
    select (now() at time zone 'Asia/Dhaka') as ts
  ),
  days as (
    select (t.ts::date + g) as d
    from today t, generate_series(0, greatest(least(p_days, 30), 1) - 1) as g
  )
  select
    days.d,
    s.id,
    s.start_time,
    s.end_time,
    s.capacity::int,
    (
      select count(*)::int
      from public.training_bookings b
      where b.slot_id = s.id
        and b.slot_date = days.d
        and b.status in ('requested', 'scheduled')
    )
  from days
  join public.training_call_slots s
    on s.weekday = extract(dow from days.d)::int
   and s.is_active
  cross join today t
  -- A window that has already ended today cannot be booked.
  where days.d > t.ts::date or s.end_time > t.ts::time
  order by days.d, s.start_time;
$$;

-- ---------------------------------------------------------------------------
-- RPC: book a slot. Returns the new booking id.
-- Errors (SQLSTATE P0001, message is the code):
--   not_signed_in, slot_not_found, slot_in_past, slot_full, already_booked
-- ---------------------------------------------------------------------------
create or replace function public.book_training_slot(
  p_slot_id uuid,
  p_date date,
  p_phone text default null,
  p_note text default null,
  p_shop_id uuid default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_slot public.training_call_slots;
  v_now timestamp := now() at time zone 'Asia/Dhaka';
  v_taken int;
  v_id uuid;
begin
  if v_user is null then
    raise exception 'not_signed_in';
  end if;

  select * into v_slot
  from public.training_call_slots
  where id = p_slot_id and is_active
  for update;  -- serialises bookings of the same slot
  if not found or v_slot.weekday <> extract(dow from p_date)::int then
    raise exception 'slot_not_found';
  end if;

  if p_date < v_now::date
     or (p_date = v_now::date and v_slot.end_time <= v_now::time)
     or p_date > v_now::date + 30 then
    raise exception 'slot_in_past';
  end if;

  if exists (
    select 1 from public.training_bookings
    where user_id = v_user and status in ('requested', 'scheduled')
  ) then
    raise exception 'already_booked';
  end if;

  select count(*) into v_taken
  from public.training_bookings
  where slot_id = p_slot_id
    and slot_date = p_date
    and status in ('requested', 'scheduled');
  if v_taken >= v_slot.capacity then
    raise exception 'slot_full';
  end if;

  insert into public.training_bookings (
    user_id, shop_id, phone, note, status,
    slot_id, slot_date, slot_start, slot_end, preferred_time
  ) values (
    v_user,
    -- Only the caller's own shop.
    (select id from public.user_business_profiles
      where id = p_shop_id and user_id = v_user),
    nullif(left(trim(coalesce(p_phone, '')), 20), ''),
    nullif(left(trim(coalesce(p_note, '')), 300), ''),
    'requested',
    v_slot.id, p_date, v_slot.start_time, v_slot.end_time,
    to_char(p_date, 'YYYY-MM-DD') || ' '
      || to_char(v_slot.start_time, 'HH24:MI') || '-'
      || to_char(v_slot.end_time, 'HH24:MI')
  )
  returning id into v_id;

  return v_id;
exception
  when unique_violation then
    raise exception 'already_booked';
end;
$$;

-- ---------------------------------------------------------------------------
-- RPC: the user cancels their own open booking. Returns true if one was
-- cancelled.
-- ---------------------------------------------------------------------------
create or replace function public.cancel_my_training_booking()
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count int;
begin
  if auth.uid() is null then
    raise exception 'not_signed_in';
  end if;
  update public.training_bookings
     set status = 'cancelled', cancelled_by = 'user', updated_at = now()
   where user_id = auth.uid()
     and status in ('requested', 'scheduled');
  get diagnostics v_count = row_count;
  return v_count > 0;
end;
$$;

revoke all on function public.training_slot_availability(int) from public, anon;
revoke all on function public.book_training_slot(uuid, date, text, text, uuid) from public, anon;
revoke all on function public.cancel_my_training_booking() from public, anon;
grant execute on function public.training_slot_availability(int) to authenticated;
grant execute on function public.book_training_slot(uuid, date, text, text, uuid) to authenticated;
grant execute on function public.cancel_my_training_booking() to authenticated;

-- The admin panel (Laravel, service role) reads and edits both tables.
grant select, insert, update, delete on public.training_call_slots to service_role;
grant select, insert, update, delete on public.training_bookings to service_role;
grant execute on function public.training_slot_availability(int) to service_role;

-- Admin panel (service role) keeps updated_at current.
create or replace function public.training_touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists training_bookings_touch on public.training_bookings;
create trigger training_bookings_touch
  before update on public.training_bookings
  for each row execute function public.training_touch_updated_at();

drop trigger if exists training_call_slots_touch on public.training_call_slots;
create trigger training_call_slots_touch
  before update on public.training_call_slots
  for each row execute function public.training_touch_updated_at();
