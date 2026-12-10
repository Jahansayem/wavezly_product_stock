-- Tutorial videos (HkEmptyState): one optional "how this feature works" video
-- per screen. The app shows the dashed tutorial card on a screen's empty state
-- only when that screen has an active row here, so links are added, changed or
-- hidden without an app release.
--
-- Server-only: the app reads this table directly and caches the rows in
-- SharedPreferences (no SQLite copy, not a sync table). Rows are managed from
-- the dashboard or with the service role; clients can only read.
--
-- screen_key values the app uses: 'cashbox', 'sell_ledger', 'buy_ledger',
-- 'due_ledger', 'expense', 'stock', 'products' (more as screens adopt it).

create table if not exists public.tutorial_videos (
  screen_key text primary key check (length(btrim(screen_key)) > 0),
  title text not null default '',
  youtube_url text not null check (length(btrim(youtube_url)) > 0),
  thumbnail_url text,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function public.tutorial_videos_touch_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists trg_tutorial_videos_updated_at on public.tutorial_videos;
create trigger trg_tutorial_videos_updated_at
  before update on public.tutorial_videos
  for each row execute function public.tutorial_videos_touch_updated_at();

alter table public.tutorial_videos enable row level security;

-- Read: signed-in users, active rows only. No insert/update/delete policy, so
-- clients cannot write; the service role bypasses RLS.
drop policy if exists tutorial_videos_read_active on public.tutorial_videos;
create policy tutorial_videos_read_active
  on public.tutorial_videos
  for select
  to authenticated
  using (active);

-- Supabase's default grants include TRUNCATE, TRIGGER and REFERENCES, and
-- RLS does not stop TRUNCATE, so drop everything and grant only SELECT.
revoke all on public.tutorial_videos from anon, authenticated;
grant select on public.tutorial_videos to authenticated;

-- No seed rows: there are no Halkhata tutorial videos yet, so every card stays
-- hidden until a row is added.
