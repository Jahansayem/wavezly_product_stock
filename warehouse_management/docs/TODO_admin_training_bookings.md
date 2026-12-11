# TODO: training bookings in the admin panel

Added with F15c (অ্যাপ ট্রেইনিং › প্রশিক্ষণ কল). Out of scope for the app change.

The app now inserts a row into the Supabase table `training_bookings`
(migration `supabase/migrations/20261220_training_bookings.sql`) when a user
taps **ট্রেনিং বুক করুন** and confirms. Nobody sees these requests yet.

## What the admin panel (`../laravel-stripe-saas-billing`) should do

- List `training_bookings`, newest first, filterable by `status`
  (`requested`, `scheduled`, `done`, `cancelled`).
- Show the user's phone (`phone`), shop (`shop_id` → `user_business_profiles`),
  `preferred_time` and `created_at`, with a tap-to-call link.
- Let staff move a booking to `scheduled`, `done` or `cancelled`. This must use
  the service role: the app's RLS only allows users to insert and read their
  own rows.
- A user may have only one open (`requested`/`scheduled`) booking at a time
  (unique partial index). Closing it (`done`/`cancelled`) re-enables the
  button in the app the next time the tab opens.

## Before this goes live

- Apply the migration to the Supabase project.
- Optional: notify staff (email/Slack) on insert, e.g. with a database
  webhook.
