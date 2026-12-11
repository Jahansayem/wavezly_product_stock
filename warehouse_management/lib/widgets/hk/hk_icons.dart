import 'package:flutter/material.dart';

/// Halkhata's illustrated icons: Microsoft Fluent Emoji, "Flat" style (MIT,
/// see `assets/icons/hk/LICENSE.txt`). Each value draws
/// `assets/icons/hk/<fileName>.svg` in its own colours (see `HkIcon`).
///
/// For tiles and cards only. App-bar actions and the bottom nav use
/// single-colour Material outline icons.
enum HkIcons {
  // কেনা / বেচা
  buy('buy', Icons.add_shopping_cart),
  sell('sell', Icons.sell),
  // খাতা সমূহ
  buyLedger('buy_ledger', Icons.menu_book),
  sellLedger('sell_ledger', Icons.receipt_long),
  dueLedger('due_ledger', Icons.pending_actions),
  expenseLedger('expense_ledger', Icons.payments),
  // আপনার ব্যবসার জন্য
  expiredProducts('expired_products', Icons.event_busy),
  stock('stock', Icons.warehouse),
  topup('topup', Icons.smartphone),
  businessReport('business_report', Icons.analytics),
  // অন্যান্য
  cashbox('cashbox', Icons.point_of_sale),
  productList('product_list', Icons.inventory_2),
  warranty('warranty', Icons.verified),
  marketing('marketing', Icons.campaign),
  contacts('contacts', Icons.groups),
  appAccess('app_access', Icons.admin_panel_settings),
  printer('printer', Icons.print),
  capital('capital', Icons.account_balance_wallet),
  appTraining('app_training', Icons.school_outlined),
  growthPartner('growth_partner', Icons.handshake_outlined),
  recycleBin('recycle_bin', Icons.delete_outline_rounded),
  // Home cards
  liveChat('live_chat', Icons.chat),
  // খরচের ধরন
  expenseSalary('expense_salary', Icons.payments),
  expensePurchase('expense_purchase', Icons.inventory_2),
  expenseBill('expense_bill', Icons.receipt),
  expenseRent('expense_rent', Icons.storefront),
  expenseDefault('expense_default', Icons.sell_outlined),
  // অনলাইন শপ tools
  shopSettings('shop_settings', Icons.settings),
  onlineProducts('online_products', Icons.inventory_2),
  orderList('order_list', Icons.list_alt),
  themes('themes', Icons.palette_outlined),
  customDomain('custom_domain', Icons.public),
  delivery('delivery', Icons.local_shipping),
  appBuild('app_build', Icons.build_outlined),
  featuredProducts('featured_products', Icons.star_outline),
  marketingSeo('marketing_seo', Icons.manage_search),
  shopPolicy('shop_policy', Icons.policy_outlined),
  fraudCheck('fraud_check', Icons.gpp_good_outlined),
  promoCode('promo_code', Icons.local_offer_outlined),
  customization('customization', Icons.tune),
  message('message', Icons.chat_bubble_outline),
  website('website', Icons.language),
  linkCopy('link_copy', Icons.copy_outlined),
  qrCode('qr_code', Icons.qr_code_2),
  // বাড়তি আয় services
  commissionSales('commission_sales', Icons.handshake_outlined),
  rechargeBills('recharge_bills', Icons.bolt),
  doctor('doctor', Icons.medical_services_outlined),
  consult('consult', Icons.lightbulb_outline),
  successStory('success_story', Icons.emoji_events_outlined),
  // Other cards
  emptyState('empty_state', Icons.folder_open),
  notification('notification', Icons.notifications_none),
  backup('backup', Icons.cloud_upload_outlined);

  const HkIcons(this.fileName, this.fallback);

  /// SVG file name without extension, in `assets/icons/hk/`.
  final String fileName;

  /// Material icon drawn if the SVG can't be loaded.
  final IconData fallback;

  String get assetPath => 'assets/icons/hk/$fileName.svg';

  /// Drawn size when none is given: 36dp tiles, 96dp empty states.
  double get defaultSize => this == HkIcons.emptyState ? 96 : 36;
}
