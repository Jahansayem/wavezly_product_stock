# Halkhata icon brief

Brief for the designer drawing Halkhata's own illustrated icon set. The app
already loads these files from `assets/icons/hk/`; until a file is delivered,
the app draws a Material stand-in, so icons can be delivered in any order.

The source of truth for the list is `lib/widgets/hk/hk_icons.dart` (`HkIcons`).
A test fails if a file name there is missing from this brief. In a debug build,
Settings → **Icon gallery (debug)** shows every icon at its drawn size and
whether its SVG has arrived.

## Originality

The set must be original Halkhata work. Do **not** trace, redraw or imitate
the icons of any competitor app (or any other product's icon set), and do not
use third-party brand marks — for example, the WhatsApp-support icon is a
generic chat bubble with a headset, not the WhatsApp logo.

## Style

- Flat and multi-colour: each icon uses 2–3 colours from the Halkhata palette.
  - Teal `#0D9488` / `#26A69A` (dark `#00897B`)
  - Royal blue `#2A5FD1` (app accent)
  - Yellow `#FACC15` / `#FFC838`
  - Orange `#F97316`
  - Neutrals for outlines and detail: `#374151`, `#E5E7EB`, white
- Soft, rounded outlines and corners; no hard drop shadows or gradients.
- Theme: a friendly neighbourhood shop and its bookkeeping — ledgers, cash,
  boxes, shopfronts, receipts.
- All icons in a group should read as one family (same stroke weight, corner
  radius and level of detail).

## Sizes

| Kind | Canvas | Drawn area | Colour |
|---|---|---|---|
| Tiles (home, expense, online shop, বাড়তি আয়) | 48 × 48 | 32–36dp, centred | 2–3 palette colours |
| App-bar actions | 24 × 24 | 22–25dp | single colour (app tints it) |
| Bottom nav | 24 × 24 | 22–25dp | single colour; one outline and one filled file per tab |
| Empty states | 96 × 96 | up to 96dp | 2–3 palette colours |

## Format

- SVG, one file per icon, with a `viewBox` matching the canvas above
  (e.g. `viewBox="0 0 48 48"`).
- **No text or letters inside icons** (labels are drawn by the app, in Bangla).
- No embedded raster images, fonts, scripts, filters or CSS `<style>` blocks;
  use presentation attributes (`fill`, `stroke`) — the app renders with
  flutter_svg.
- Single-colour icons (app bar, nav) use one solid fill colour only, so the
  app can recolour them.
- Use the exact file names below (lower-case, underscores), and deliver them
  into `assets/icons/hk/`.

## File list (67 icons)

### খাতা সমূহ (home, 4 tiles)

| File | Used for | Description |
|---|---|---|
| `purchase_book.svg` | কেনার খাতা | Purchase ledger: an open book with a shopping bag. |
| `sales_book.svg` | বেচার খাতা | Sales ledger: an open book with a coin or price tag. |
| `due_book.svg` | বাকির খাতা | Due/credit ledger: a book with a small clock or pending mark. |
| `expense_book.svg` | খরচের খাতা | Expense ledger: a book with banknotes leaving it. |

### আপনার ব্যবসার জন্য (home, 4 tiles)

| File | Used for | Description |
|---|---|---|
| `contacts.svg` | যোগাযোগ | Contacts: two or three friendly people (customers and suppliers). |
| `product_list.svg` | পণ্যের তালিকা | Product list: a box with a short checklist. |
| `stock_book.svg` | স্টকের হিসাব | Stock: stacked boxes on a shelf. |
| `business_report.svg` | ব্যবসার রিপোর্ট | Business report: a sheet with a rising bar chart. |

### অন্যান্য (home, 11 tiles)

| File | Used for | Description |
|---|---|---|
| `cashbox.svg` | ক্যাশবক্স | Cashbox: a shop cash drawer with notes and coins. |
| `app_access.svg` | অ্যাপ অ্যাক্সেস | App access: a person with a shield or key. |
| `marketing.svg` | মার্কেটিং | Marketing: a megaphone. |
| `top_up.svg` | টপ আপ | Mobile top-up: a phone with a plus or lightning mark. |
| `warranty.svg` | ওয়ারেন্টি | Warranty: a badge or seal with a tick. |
| `expiry.svg` | মেয়াদোত্তীর্ণ | Expired products: a calendar page with a cross or a timer. |
| `printer.svg` | প্রিন্টার | Receipt printer: a small printer with a slip coming out. |
| `capital.svg` | পুঁজি | Capital: a wallet with a coin. |
| `recycle_bin.svg` | রিসাইকেল বিন | Recycle bin: a bin with a restore arrow. |
| `app_training.svg` | অ্যাপ ট্রেইনিং | App training: a phone with a play button and a graduation cap. |
| `growth_partner.svg` | গ্রোথ পার্টনার | Growth partner: a handshake over a small rising chart. |

### কেনা / বেচা (home, big buttons)

| File | Used for | Description |
|---|---|---|
| `buy.svg` | কেনা | Buy stock: a shopping cart with a plus. |
| `sell.svg` | বেচা | Sell: a price tag, or goods handed over a counter. |

### Expense categories

| File | Used for | Description |
|---|---|---|
| `expense_salary.svg` | বেতন | Salary expense: an envelope with banknotes. |
| `expense_purchase.svg` | কেনা (খরচ) | Purchase expense: a box with a coin. |
| `expense_bill.svg` | বিল | Utility bill: a receipt with a light bulb or a drop. |
| `expense_rent.svg` | ভাড়া | Rent: a shopfront with a key. |
| `expense_transport.svg` | পরিবহন | Transport: a small delivery van or rickshaw van. |
| `expense_default.svg` | অন্যান্য খরচ | Any other expense: a generic tag or folder. |

### Online-shop tools (14)

| File | Used for | Description |
|---|---|---|
| `store_message.svg` | মেসেজ | Store messages: a phone with a chat bubble. |
| `store_settings.svg` | স্টোর সেটিংস | Store settings: a shopfront with a gear. |
| `online_products.svg` | অনলাইন প্রোডাক্ট | Online products: a box on a phone screen. |
| `order_list.svg` | অর্ডার লিস্ট | Orders: a clipboard with order lines. |
| `themes.svg` | থিমস | Themes: a paint palette. |
| `custom_domain.svg` | নিজস্ব ডোমেইন | Own domain: a globe with a browser bar. |
| `delivery_partners.svg` | ডেলিভারি মাধ্যম | Delivery: a van with a parcel. |
| `app_build.svg` | অ্যাপ বিল্ড করুন | Build an app: a phone with a small wrench or spark. |
| `featured_products.svg` | ফিচারড পণ্য | Featured products: a box with a star. |
| `marketing_seo.svg` | মার্কেটিং & SEO | Marketing and SEO: a megaphone with a magnifier. |
| `shop_policy.svg` | শপ পলিসি | Shop policy: a document with a shield. |
| `fraud_check.svg` | ফ্রড চেক | Fraud check: a person with a shield and tick. |
| `promo_code.svg` | প্রোমো কোড | Promo code: a coupon with a percent sign. |
| `customization.svg` | কাস্টমাইজেশন | Customisation: sliders. |

### বাড়তি আয় services

| File | Used for | Description |
|---|---|---|
| `service_import.svg` | বিদেশ থেকে পণ্য আনুন | Import from abroad: a parcel with a small plane or globe. |
| `service_dropship.svg` | বিনা পুঁজিতে বিক্রি | Sell without capital: a shopfront with a commission coin. |
| `service_recharge.svg` | রিচার্জ ও বিল পেমেন্ট | Recharge and bills: a phone and a lightning bolt. |
| `service_doctor.svg` | ডাক্তার এপয়েন্টমেন্ট | Doctor appointment: a stethoscope with a calendar. |
| `service_default.svg` | অন্যান্য সার্ভিস | Any other service: a generic service tile. |
| `consult_expert.svg` | পরামর্শ নিন | Expert advice: a light bulb with small rays. |

### Bottom navigation (single colour, outline + filled)

| File | Used for | Description |
|---|---|---|
| `nav_shop.svg` | অনলাইন শপ | Nav, inactive: shopfront outline. |
| `nav_shop_filled.svg` | অনলাইন শপ (সক্রিয়) | Nav, active: filled shopfront. |
| `nav_home.svg` | হোম | Nav, inactive: home outline. |
| `nav_home_filled.svg` | হোম (সক্রিয়) | Nav, active: filled home. |
| `nav_extra_income.svg` | বাড়তি আয় | Nav, inactive: banknote/coin outline. |
| `nav_extra_income_filled.svg` | বাড়তি আয় (সক্রিয়) | Nav, active: filled banknote/coin. |

### App-bar actions (single colour)

| File | Used for | Description |
|---|---|---|
| `back.svg` | পেছনে | Back arrow, pointing left. |
| `help.svg` | সাহায্য | Help: a question mark in a circle. |
| `pdf.svg` | পিডিএফ | PDF export: a page with a folded corner and a down arrow (no letters). |
| `more.svg` | আরও | More: three vertical dots. |
| `history.svg` | ইতিহাস | History: a clock with a counter-clockwise arrow. |
| `whatsapp_support.svg` | হোয়াটসঅ্যাপ সাপোর্ট | Chat support: a speech bubble with a headset (not the WhatsApp logo). |
| `bell.svg` | নোটিফিকেশন | Notifications: a bell. |
| `settings.svg` | সেটিংস | Settings: a gear. |

### Empty states

| File | Used for | Description |
|---|---|---|
| `empty_due.svg` | এখনও কোনো বাকি নেই | No dues yet: a closed ledger with a happy tick. |
| `empty_transactions.svg` | কোন লেনদেন পাওয়া যায়নি | No transactions: an empty receipt roll. |
| `empty_products.svg` | কোনো পণ্য নেই | No products: an open, empty box. |
| `empty_expense.svg` | কোনো খরচ নেই | No expenses: a wallet with nothing leaving it. |
| `empty_report.svg` | রিপোর্টে কিছু নেই | Empty report: a chart sheet with no bars. |
| `empty_generic.svg` | কিছু নেই | Generic empty state: an empty tray or shop basket. |
