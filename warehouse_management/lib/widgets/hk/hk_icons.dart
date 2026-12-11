import 'package:flutter/material.dart';

/// How an [HkIcons] value is drawn, which sets its default size.
enum HkIconKind {
  /// Multi-colour tile icon, drawn 32–36dp on a 48dp canvas.
  tile(36),

  /// Single-colour app-bar action, 22–25dp.
  appBar(24),

  /// Single-colour bottom-nav icon (outline and filled), 22–25dp.
  nav(24),

  /// Larger multi-colour empty-state illustration.
  empty(96);

  const HkIconKind(this.defaultSize);

  final double defaultSize;
}

/// Every Halkhata-owned icon. Each value's artwork lives at
/// `assets/icons/hk/<fileName>.svg`; until the designer delivers it,
/// [fallback] is drawn instead (see `HkIcon`).
///
/// Keep `docs/icon-brief.md` in step with this list; a test checks that every
/// [fileName] appears there.
enum HkIcons {
  // খাতা সমূহ
  purchaseBook(
    'purchase_book',
    Icons.menu_book,
    HkIconKind.tile,
    'কেনার খাতা',
    'Purchase ledger: an open book with a shopping bag.',
  ),
  salesBook(
    'sales_book',
    Icons.receipt_long,
    HkIconKind.tile,
    'বেচার খাতা',
    'Sales ledger: an open book with a coin or price tag.',
  ),
  dueBook(
    'due_book',
    Icons.pending_actions,
    HkIconKind.tile,
    'বাকির খাতা',
    'Due/credit ledger: a book with a small clock or pending mark.',
  ),
  expenseBook(
    'expense_book',
    Icons.payments,
    HkIconKind.tile,
    'খরচের খাতা',
    'Expense ledger: a book with banknotes leaving it.',
  ),

  // আপনার ব্যবসার জন্য
  contacts(
    'contacts',
    Icons.groups,
    HkIconKind.tile,
    'যোগাযোগ',
    'Contacts: two or three friendly people (customers and suppliers).',
  ),
  productList(
    'product_list',
    Icons.inventory_2,
    HkIconKind.tile,
    'পণ্যের তালিকা',
    'Product list: a box with a short checklist.',
  ),
  stockBook(
    'stock_book',
    Icons.warehouse,
    HkIconKind.tile,
    'স্টকের হিসাব',
    'Stock: stacked boxes on a shelf.',
  ),
  businessReport(
    'business_report',
    Icons.analytics,
    HkIconKind.tile,
    'ব্যবসার রিপোর্ট',
    'Business report: a sheet with a rising bar chart.',
  ),

  // অন্যান্য
  cashbox(
    'cashbox',
    Icons.point_of_sale,
    HkIconKind.tile,
    'ক্যাশবক্স',
    'Cashbox: a shop cash drawer with notes and coins.',
  ),
  appAccess(
    'app_access',
    Icons.admin_panel_settings,
    HkIconKind.tile,
    'অ্যাপ অ্যাক্সেস',
    'App access: a person with a shield or key.',
  ),
  marketing(
    'marketing',
    Icons.campaign,
    HkIconKind.tile,
    'মার্কেটিং',
    'Marketing: a megaphone.',
  ),
  topUp(
    'top_up',
    Icons.smartphone,
    HkIconKind.tile,
    'টপ আপ',
    'Mobile top-up: a phone with a plus or lightning mark.',
  ),
  warranty(
    'warranty',
    Icons.verified,
    HkIconKind.tile,
    'ওয়ারেন্টি',
    'Warranty: a badge or seal with a tick.',
  ),
  expiry(
    'expiry',
    Icons.event_busy,
    HkIconKind.tile,
    'মেয়াদোত্তীর্ণ',
    'Expired products: a calendar page with a cross or a timer.',
  ),
  printer(
    'printer',
    Icons.print,
    HkIconKind.tile,
    'প্রিন্টার',
    'Receipt printer: a small printer with a slip coming out.',
  ),
  capital(
    'capital',
    Icons.account_balance_wallet,
    HkIconKind.tile,
    'পুঁজি',
    'Capital: a wallet with a coin.',
  ),
  recycleBin(
    'recycle_bin',
    Icons.delete_outline_rounded,
    HkIconKind.tile,
    'রিসাইকেল বিন',
    'Recycle bin: a bin with a restore arrow.',
  ),
  appTraining(
    'app_training',
    Icons.school_outlined,
    HkIconKind.tile,
    'অ্যাপ ট্রেইনিং',
    'App training: a phone with a play button and a graduation cap.',
  ),
  growthPartner(
    'growth_partner',
    Icons.handshake_outlined,
    HkIconKind.tile,
    'গ্রোথ পার্টনার',
    'Growth partner: a handshake over a small rising chart.',
  ),

  // কেনা / বেচা
  buy(
    'buy',
    Icons.add_shopping_cart,
    HkIconKind.tile,
    'কেনা',
    'Buy stock: a shopping cart with a plus.',
  ),
  sell(
    'sell',
    Icons.sell,
    HkIconKind.tile,
    'বেচা',
    'Sell: a price tag, or goods handed over a counter.',
  ),

  // খরচের ধরন
  expenseSalary(
    'expense_salary',
    Icons.payments,
    HkIconKind.tile,
    'বেতন',
    'Salary expense: an envelope with banknotes.',
  ),
  expensePurchase(
    'expense_purchase',
    Icons.inventory_2,
    HkIconKind.tile,
    'কেনা (খরচ)',
    'Purchase expense: a box with a coin.',
  ),
  expenseBill(
    'expense_bill',
    Icons.receipt,
    HkIconKind.tile,
    'বিল',
    'Utility bill: a receipt with a light bulb or a drop.',
  ),
  expenseRent(
    'expense_rent',
    Icons.storefront,
    HkIconKind.tile,
    'ভাড়া',
    'Rent: a shopfront with a key.',
  ),
  expenseTransport(
    'expense_transport',
    Icons.local_shipping,
    HkIconKind.tile,
    'পরিবহন',
    'Transport: a small delivery van or rickshaw van.',
  ),
  expenseDefault(
    'expense_default',
    Icons.category,
    HkIconKind.tile,
    'অন্যান্য খরচ',
    'Any other expense: a generic tag or folder.',
  ),

  // অনলাইন শপ
  storeMessage(
    'store_message',
    Icons.message_outlined,
    HkIconKind.tile,
    'মেসেজ',
    'Store messages: a phone with a chat bubble.',
  ),
  storeSettings(
    'store_settings',
    Icons.settings_outlined,
    HkIconKind.tile,
    'স্টোর সেটিংস',
    'Store settings: a shopfront with a gear.',
  ),
  onlineProducts(
    'online_products',
    Icons.inventory_2_outlined,
    HkIconKind.tile,
    'অনলাইন প্রোডাক্ট',
    'Online products: a box on a phone screen.',
  ),
  orderList(
    'order_list',
    Icons.receipt_long_outlined,
    HkIconKind.tile,
    'অর্ডার লিস্ট',
    'Orders: a clipboard with order lines.',
  ),
  themes(
    'themes',
    Icons.palette_outlined,
    HkIconKind.tile,
    'থিমস',
    'Themes: a paint palette.',
  ),
  customDomain(
    'custom_domain',
    Icons.language,
    HkIconKind.tile,
    'নিজস্ব ডোমেইন',
    'Own domain: a globe with a browser bar.',
  ),
  deliveryPartners(
    'delivery_partners',
    Icons.local_shipping_outlined,
    HkIconKind.tile,
    'ডেলিভারি মাধ্যম',
    'Delivery: a van with a parcel.',
  ),
  appBuild(
    'app_build',
    Icons.phone_android,
    HkIconKind.tile,
    'অ্যাপ বিল্ড করুন',
    'Build an app: a phone with a small wrench or spark.',
  ),
  featuredProducts(
    'featured_products',
    Icons.star_outline,
    HkIconKind.tile,
    'ফিচারড পণ্য',
    'Featured products: a box with a star.',
  ),
  marketingSeo(
    'marketing_seo',
    Icons.campaign_outlined,
    HkIconKind.tile,
    'মার্কেটিং & SEO',
    'Marketing and SEO: a megaphone with a magnifier.',
  ),
  shopPolicy(
    'shop_policy',
    Icons.policy_outlined,
    HkIconKind.tile,
    'শপ পলিসি',
    'Shop policy: a document with a shield.',
  ),
  fraudCheck(
    'fraud_check',
    Icons.verified_user_outlined,
    HkIconKind.tile,
    'ফ্রড চেক',
    'Fraud check: a person with a shield and tick.',
  ),
  promoCode(
    'promo_code',
    Icons.local_offer_outlined,
    HkIconKind.tile,
    'প্রোমো কোড',
    'Promo code: a coupon with a percent sign.',
  ),
  customization(
    'customization',
    Icons.tune,
    HkIconKind.tile,
    'কাস্টমাইজেশন',
    'Customisation: sliders.',
  ),

  // বাড়তি আয় (partner_services.icon keys)
  serviceImport(
    'service_import',
    Icons.local_shipping_outlined,
    HkIconKind.tile,
    'বিদেশ থেকে পণ্য আনুন',
    'Import from abroad: a parcel with a small plane or globe.',
  ),
  serviceDropship(
    'service_dropship',
    Icons.storefront_outlined,
    HkIconKind.tile,
    'বিনা পুঁজিতে বিক্রি',
    'Sell without capital: a shopfront with a commission coin.',
  ),
  serviceRecharge(
    'service_recharge',
    Icons.bolt,
    HkIconKind.tile,
    'রিচার্জ ও বিল পেমেন্ট',
    'Recharge and bills: a phone and a lightning bolt.',
  ),
  serviceDoctor(
    'service_doctor',
    Icons.medical_services_outlined,
    HkIconKind.tile,
    'ডাক্তার এপয়েন্টমেন্ট',
    'Doctor appointment: a stethoscope with a calendar.',
  ),
  serviceDefault(
    'service_default',
    Icons.apps,
    HkIconKind.tile,
    'অন্যান্য সার্ভিস',
    'Any other service: a generic service tile.',
  ),
  consultExpert(
    'consult_expert',
    Icons.lightbulb_outline,
    HkIconKind.tile,
    'পরামর্শ নিন',
    'Expert advice: a light bulb with small rays.',
  ),

  // বটম নেভিগেশন
  navShop(
    'nav_shop',
    Icons.storefront_outlined,
    HkIconKind.nav,
    'অনলাইন শপ',
    'Nav, inactive: shopfront outline.',
  ),
  navShopFilled(
    'nav_shop_filled',
    Icons.storefront,
    HkIconKind.nav,
    'অনলাইন শপ (সক্রিয়)',
    'Nav, active: filled shopfront.',
  ),
  navHome(
    'nav_home',
    Icons.home_outlined,
    HkIconKind.nav,
    'হোম',
    'Nav, inactive: home outline.',
  ),
  navHomeFilled(
    'nav_home_filled',
    Icons.home,
    HkIconKind.nav,
    'হোম (সক্রিয়)',
    'Nav, active: filled home.',
  ),
  navExtraIncome(
    'nav_extra_income',
    Icons.payments_outlined,
    HkIconKind.nav,
    'বাড়তি আয়',
    'Nav, inactive: banknote/coin outline.',
  ),
  navExtraIncomeFilled(
    'nav_extra_income_filled',
    Icons.payments,
    HkIconKind.nav,
    'বাড়তি আয় (সক্রিয়)',
    'Nav, active: filled banknote/coin.',
  ),

  // অ্যাপ বার
  back(
    'back',
    Icons.arrow_back,
    HkIconKind.appBar,
    'পেছনে',
    'Back arrow, pointing left.',
  ),
  help(
    'help',
    Icons.help_outline,
    HkIconKind.appBar,
    'সাহায্য',
    'Help: a question mark in a circle.',
  ),
  pdf(
    'pdf',
    Icons.picture_as_pdf,
    HkIconKind.appBar,
    'পিডিএফ',
    'PDF export: a page with a folded corner and a down arrow (no letters).',
  ),
  more(
    'more',
    Icons.more_vert,
    HkIconKind.appBar,
    'আরও',
    'More: three vertical dots.',
  ),
  history(
    'history',
    Icons.history,
    HkIconKind.appBar,
    'ইতিহাস',
    'History: a clock with a counter-clockwise arrow.',
  ),
  whatsappSupport(
    'whatsapp_support',
    Icons.chat,
    HkIconKind.appBar,
    'হোয়াটসঅ্যাপ সাপোর্ট',
    'Chat support: a speech bubble with a headset (not the WhatsApp logo).',
  ),
  bell(
    'bell',
    Icons.notifications,
    HkIconKind.appBar,
    'নোটিফিকেশন',
    'Notifications: a bell.',
  ),
  settings(
    'settings',
    Icons.settings,
    HkIconKind.appBar,
    'সেটিংস',
    'Settings: a gear.',
  ),

  // খালি অবস্থা
  emptyDue(
    'empty_due',
    Icons.people_outline,
    HkIconKind.empty,
    'এখনও কোনো বাকি নেই',
    'No dues yet: a closed ledger with a happy tick.',
  ),
  emptyTransactions(
    'empty_transactions',
    Icons.receipt_long,
    HkIconKind.empty,
    'কোন লেনদেন পাওয়া যায়নি',
    'No transactions: an empty receipt roll.',
  ),
  emptyProducts(
    'empty_products',
    Icons.inventory_2_outlined,
    HkIconKind.empty,
    'কোনো পণ্য নেই',
    'No products: an open, empty box.',
  ),
  emptyExpense(
    'empty_expense',
    Icons.receipt_long,
    HkIconKind.empty,
    'কোনো খরচ নেই',
    'No expenses: a wallet with nothing leaving it.',
  ),
  emptyReport(
    'empty_report',
    Icons.analytics_outlined,
    HkIconKind.empty,
    'রিপোর্টে কিছু নেই',
    'Empty report: a chart sheet with no bars.',
  ),
  emptyGeneric(
    'empty_generic',
    Icons.inbox_outlined,
    HkIconKind.empty,
    'কিছু নেই',
    'Generic empty state: an empty tray or shop basket.',
  );

  const HkIcons(
    this.fileName,
    this.fallback,
    this.kind,
    this.label,
    this.description,
  );

  /// SVG file name without extension, in `assets/icons/hk/`.
  final String fileName;

  /// Material icon drawn while the SVG is missing.
  final IconData fallback;

  final HkIconKind kind;

  /// Bangla label of the place the icon is used (for the gallery and brief).
  final String label;

  /// One-line description for the designer.
  final String description;

  String get assetPath => 'assets/icons/hk/$fileName.svg';
}
