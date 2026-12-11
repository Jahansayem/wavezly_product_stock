-- F15c: one table for every Halkhata tutorial video.
--
-- Extends the F3 `tutorial_videos` table (empty-state cards, keyed by
-- screen_key) so it also drives the "ট্রেনিং ভিডিও" tab of অ্যাপ ট্রেইনিং:
--   * id becomes the primary key; screen_key stays unique but optional
--     (training-only rows have none).
--   * youtube_id replaces youtube_url (kept, now optional, for old rows).
--   * title_bn / title_en, sort_order, show_in_training, is_vertical.
--
-- Rows with a null youtube_id (and no youtube_url) are hidden in the app
-- until a video is added, so the 16 seeded topics show nothing yet.
-- RLS is unchanged: signed-in users read active rows, clients never write.

alter table public.tutorial_videos
  add column if not exists id uuid not null default gen_random_uuid(),
  add column if not exists title_bn text,
  add column if not exists title_en text,
  add column if not exists youtube_id text,
  add column if not exists sort_order integer not null default 0,
  add column if not exists show_in_training boolean not null default false,
  add column if not exists is_vertical boolean not null default false;

update public.tutorial_videos
   set title_bn = title
 where title_bn is null and length(btrim(title)) > 0;

-- Primary key: screen_key -> id.
alter table public.tutorial_videos
  drop constraint if exists tutorial_videos_pkey;
alter table public.tutorial_videos
  add constraint tutorial_videos_pkey primary key (id);

alter table public.tutorial_videos
  alter column screen_key drop not null;
alter table public.tutorial_videos
  drop constraint if exists tutorial_videos_screen_key_check;
alter table public.tutorial_videos
  add constraint tutorial_videos_screen_key_check
  check (screen_key is null or length(btrim(screen_key)) > 0);
create unique index if not exists tutorial_videos_screen_key_key
  on public.tutorial_videos (screen_key)
  where screen_key is not null;

alter table public.tutorial_videos
  alter column youtube_url drop not null;
alter table public.tutorial_videos
  drop constraint if exists tutorial_videos_youtube_url_check;

alter table public.tutorial_videos
  drop constraint if exists tutorial_videos_has_title;
alter table public.tutorial_videos
  add constraint tutorial_videos_has_title
  check (length(btrim(coalesce(title_bn, title, ''))) > 0);

alter table public.tutorial_videos
  drop constraint if exists tutorial_videos_youtube_id_check;
alter table public.tutorial_videos
  add constraint tutorial_videos_youtube_id_check
  check (youtube_id is null or youtube_id ~ '^[A-Za-z0-9_-]{6,20}$');

create index if not exists idx_tutorial_videos_training
  on public.tutorial_videos (sort_order)
  where show_in_training and active;

-- Seed the 16 training topics (no videos yet). Skips any title already
-- present, so the migration can run twice.
insert into public.tutorial_videos
  (title, title_bn, title_en, sort_order, show_in_training)
select v.title_bn, v.title_bn, v.title_en, v.sort_order, true
from (values
  (1,  'হালখাতার উপকারিতা দেখুন', 'See what Halkhata can do'),
  (2,  'পণ্য যুক্ত করে ব্যবসাকে গুছিয়ে নিন', 'Add products and organise your business'),
  (3,  'সহজেই পণ্য বিক্রি করুন', 'Sell products easily'),
  (4,  'পার্টি অনুযায়ী সকল পার্টির হিসাব রাখুন', 'Keep accounts for every party'),
  (5,  'সহজেই প্রতিটি বিক্রির হিসাব রাখুন', 'Track every sale'),
  (6,  'খাত অনুযায়ী মোট খরচের হিসাব রাখুন', 'Track expenses by category'),
  (7,  'সহজেই পণ্য কেনা শুরু করুন', 'Start buying stock'),
  (8,  'সহজেই সকল কেনার হিসাব রাখুন', 'Track every purchase'),
  (9,  'ব্যবসার যাবতীয় রিপোর্ট দেখুন', 'See all business reports'),
  (10, 'হিসাবের পাশাপাশি অনলাইন ব্যবসা করুন', 'Sell online too'),
  (11, 'টপ আপ এর মাধ্যমে বাড়তি আয় করুন', 'Earn extra with top-ups'),
  (12, 'কর্মচারী বা পার্টনারকে অ্যাপ অ্যাক্সেস দিন', 'Give staff or partners app access'),
  (13, 'কাস্টমার/কর্মচারী/সাপ্লায়ারকে এক স্ক্রীন থেকে যোগাযোগ করুন', 'Contact customers, staff and suppliers from one screen'),
  (14, 'কাস্টমার বা সাপ্লায়ারকে সহজেই এসএমএস পাঠান', 'Send SMS to customers or suppliers'),
  (15, 'কেনা-বেচার রিসিপ্ট প্রিন্ট করুন', 'Print sale and purchase receipts'),
  (16, 'সহজেই সকল মজুদের হিসাব রাখুন', 'Track all your stock')
) as v(sort_order, title_bn, title_en)
where not exists (
  select 1 from public.tutorial_videos t where t.title_bn = v.title_bn
);
