# Halkhata icon set

The illustrated icons are **Microsoft Fluent Emoji, "Flat" style**
(https://github.com/microsoft/fluentui-emoji), chosen by the owner. They are
MIT licensed: `assets/icons/hk/LICENSE.txt` ships with the app and is listed
on Flutter's licence page (registered in `lib/main.dart`).

- Files: `assets/icons/hk/<name>.svg`, drawn in their own colours by
  `HkIcon(HkIcons.<camelCaseName>, size: …)` (never tinted).
- Source of truth for the list: `lib/widgets/hk/hk_icons.dart`. A test checks
  that every value has its SVG, every SVG has a value, and every file is listed
  below.
- Use them for tiles and cards only (home sections, কেনা/বেচা, expense
  categories, online-shop tools, বাড়তি আয় services, onboarding steps, cards).
  App-bar actions and the bottom nav stay single-colour Material outline icons
  (22–25dp).
- In a debug build, Settings → **Icon gallery (debug)** shows every icon at
  34dp and 40dp and flags any missing file.
- Not in the set: an import / transport icon. বিদেশ থেকে পণ্য আনুন and the
  transport expense category use `delivery`.

| File | Used for | Fluent Emoji |
|---|---|---|
| `buy.svg` | কেনা | Basket |
| `sell.svg` | বেচা | Shopping bags |
| `buy_ledger.svg` | কেনার খাতা | Orange book |
| `sell_ledger.svg` | বেচার খাতা | Green book |
| `due_ledger.svg` | বাকির খাতা | Blue book |
| `expense_ledger.svg` | খরচের খাতা | Money with wings |
| `expired_products.svg` | মেয়াদোত্তীর্ণ পণ্য | Hourglass done |
| `stock.svg` | স্টকের হিসাব | Package |
| `topup.svg` | টপ আপ | Mobile phone with arrow |
| `business_report.svg` | ব্যবসার রিপোর্ট | Chart increasing |
| `cashbox.svg` | ক্যাশবক্স | Money bag |
| `product_list.svg` | প্রোডাক্ট লিস্ট | Clipboard |
| `warranty.svg` | ওয়ারেন্টি | Shield |
| `marketing.svg` | মার্কেটিং | Megaphone |
| `contacts.svg` | যোগাযোগ | Telephone |
| `app_access.svg` | অ্যাপ অ্যাক্সেস | Key |
| `printer.svg` | প্রিন্টার | Printer |
| `capital.svg` | পুঁজি | Coin |
| `app_training.svg` | অ্যাপ ট্রেইনিং | Graduation cap |
| `growth_partner.svg` | গ্রোথ পার্টনার | Handshake |
| `recycle_bin.svg` | রিসাইকেল বিন | Recycling symbol |
| `live_chat.svg` | লাইভ চ্যাট | Telephone receiver |
| `expense_salary.svg` | বেতন | Dollar banknote |
| `expense_purchase.svg` | কেনা (খরচ) | Shopping cart |
| `expense_bill.svg` | বিল | Memo |
| `expense_rent.svg` | ভাড়া | House |
| `expense_default.svg` | অন্যান্য খরচ | Pushpin |
| `shop_settings.svg` | স্টোর সেটিংস | Toolbox |
| `online_products.svg` | অনলাইন প্রোডাক্ট | Package |
| `order_list.svg` | অর্ডার লিস্ট | Clipboard |
| `themes.svg` | থিমস | Artist palette |
| `custom_domain.svg` | নিজস্ব ডোমেইন | Globe with meridians |
| `delivery.svg` | ডেলিভারি মাধ্যম | Delivery truck |
| `app_build.svg` | অ্যাপ বিল্ড করুন | Hammer and wrench |
| `featured_products.svg` | ফিচারড পণ্য | Star |
| `marketing_seo.svg` | মার্কেটিং & SEO | Magnifying glass tilted left |
| `shop_policy.svg` | শপ পলিসি | Scroll |
| `fraud_check.svg` | ফ্রড চেক | Police car light |
| `promo_code.svg` | প্রোমো কোড | Ticket |
| `customization.svg` | কাস্টমাইজেশন | Paintbrush |
| `message.svg` | মেসেজ | Closed mailbox with raised flag |
| `website.svg` | ওয়েবসাইট | World map |
| `link_copy.svg` | লিংক কপি | Bookmark |
| `qr_code.svg` | QR কোড | Mobile phone |
| `commission_sales.svg` | বিনা পুঁজিতে বিক্রি | Handshake |
| `recharge_bills.svg` | রিচার্জ ও বিল | High voltage |
| `doctor.svg` | ডাক্তার | Stethoscope |
| `consult.svg` | পরামর্শ | Light bulb |
| `success_story.svg` | সফলতার গল্প | Trophy |
| `empty_state.svg` | খালি অবস্থা | Open file folder |
| `notification.svg` | নোটিফিকেশন | Bell |
| `backup.svg` | ডাটা ব্যাকআপ | Counterclockwise arrows button |
