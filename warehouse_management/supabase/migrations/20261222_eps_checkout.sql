-- EPS online checkout for subscriptions.
--
-- NOT APPLIED to the live project. Apply it, set the function secrets and
-- deploy supabase/functions/eps_checkout before turning the EPS tile on.
--
-- * Payment channels may now be 'rocket' and 'eps'. An active 'eps' row
--   shows the EPS tile on the payment screen (its account_number is not
--   shown; use 'EPS').
-- * subscription_payment_requests gets the gateway columns. EPS rows are
--   written only by the eps_checkout function (service role); a verified
--   success marks the row approved and activates the plan.

alter table public.subscription_payment_channels
  drop constraint if exists subscription_payment_channels_method_check;
alter table public.subscription_payment_channels
  add constraint subscription_payment_channels_method_check
  check (method in ('bkash', 'nagad', 'rocket', 'eps'));

alter table public.subscription_payment_requests
  add column if not exists provider text not null default 'manual',
  add column if not exists merchant_transaction_id text,
  add column if not exists eps_transaction_id text,
  add column if not exists gateway_status text,
  add column if not exists gateway_payload jsonb,
  add column if not exists paid_at timestamptz;

alter table public.subscription_payment_requests
  drop constraint if exists subscription_payment_requests_provider_check;
alter table public.subscription_payment_requests
  add constraint subscription_payment_requests_provider_check
  check (provider in ('manual', 'eps'));

create unique index if not exists subscription_payment_requests_mtid_key
  on public.subscription_payment_requests (merchant_transaction_id)
  where merchant_transaction_id is not null;

-- TODO(owner): turn the EPS tile on once the function is deployed.
-- insert into public.subscription_payment_channels
--   (method, label_bn, account_number, instructions_bn, display_order)
-- values
--   ('eps', 'কার্ড / মোবাইল ব্যাংকিং', 'EPS',
--    'বিকাশ, নগদ, রকেট, কার্ড বা ইন্টারনেট ব্যাংকিং দিয়ে পেমেন্ট করুন।', 0);
