import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wavezly/config/online_shop_config.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/functions/toast.dart';
import 'package:wavezly/screens/online_shop/order_list_screen.dart';
import 'package:wavezly/models/online_store.dart';
import 'package:wavezly/screens/marketing/marketing_screen.dart';
import 'package:wavezly/screens/notifications_screen.dart';
import 'package:wavezly/screens/online_shop/online_products_screen.dart';
import 'package:wavezly/screens/online_shop/store_settings_screen.dart';
import 'package:wavezly/services/app_lock_service.dart';
import 'package:wavezly/services/dashboard_service.dart';
import 'package:wavezly/services/online_store_service.dart';
import 'package:wavezly/services/product_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/widgets/gradient_app_bar.dart';

/// অনলাইন শপ tab: the store hero, the shop's figures and the store tools.
///
/// Orders, earnings and visits have no backend yet and show zero. Online
/// products are the products marked "অনলাইনে বিক্রি".
class OnlineShopDashboard extends StatefulWidget {
  /// Changes each time the tab is opened, to reload the figures.
  final int refreshToken;
  final String? initialShopName;

  const OnlineShopDashboard({
    super.key,
    this.refreshToken = 0,
    this.initialShopName,
  });

  @override
  State<OnlineShopDashboard> createState() => _OnlineShopDashboardState();
}

class _OnlineShopDashboardState extends State<OnlineShopDashboard> {
  static const Color _primary = ColorPalette.blue600;

  final ProductService _productService = ProductService();
  final DashboardService _dashboardService = DashboardService();
  final OnlineStoreService _storeService = OnlineStoreService();

  String? _shopName;
  int _onlineProducts = 0;

  /// The saved store settings; null until set up (or while offline).
  OnlineStore? _store;

  // Placeholders until the online store backend exists.
  static const int _activeOrders = 0;
  static const double _earnings = 0;
  static const int _visits = 0;

  String? get _userId => SupabaseConfig.client.auth.currentUser?.id;
  String get _storeHost => _store != null
      ? '${_store!.slug}.$kOnlineStoreDomain'
      : onlineStoreHost(_shopName, _userId);
  String get _storeUrl => 'https://$_storeHost';
  bool get _isLive => _store?.isLive ?? _onlineProducts > 0;

  @override
  void initState() {
    super.initState();
    _shopName = widget.initialShopName;
    _load();
  }

  @override
  void didUpdateWidget(OnlineShopDashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken) _load();
  }

  Future<void> _load() async {
    try {
      final cached = await _dashboardService.getCachedSummary();
      final count = await _productService.countOnlineProducts();
      if (!mounted) return;
      setState(() {
        _shopName = cached?.shopName ?? _shopName;
        _onlineProducts = count;
      });
    } catch (e) {
      debugPrint('OnlineShopDashboard load error: $e');
    }
    try {
      final store = await _storeService.fetchMyStore();
      if (mounted) setState(() => _store = store);
    } catch (e) {
      debugPrint('OnlineShopDashboard store load error: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Store actions
  // ---------------------------------------------------------------------------

  Future<void> _openWebsite() async {
    final ok = await AppLockService.instance.runWithoutLock(() async {
      try {
        return await launchUrl(
          Uri.parse(_storeUrl),
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {
        return false;
      }
    });
    if (!ok) showTextToast('ওয়েবসাইট খোলা যায়নি');
  }

  Future<void> _copyLink() async {
    await Clipboard.setData(ClipboardData(text: _storeUrl));
    showTextToast('লিংক কপি হয়েছে');
  }

  Future<void> _shareLink() async {
    final name = _shopName ?? 'আমার দোকান';
    await AppLockService.instance.runWithoutLock(
      () => SharePlus.instance.share(
        ShareParams(text: '$name এর অনলাইন শপ ভিজিট করুন:\n$_storeUrl'),
      ),
    );
  }

  void _showQr() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: ColorPalette.gray300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'স্টোরের QR কোড',
                style: GoogleFonts.anekBangla(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'স্ক্যান করলেই কাস্টমার আপনার অনলাইন শপে চলে যাবে',
                textAlign: TextAlign.center,
                style: GoogleFonts.anekBangla(
                  fontSize: 13,
                  color: ColorPalette.gray500,
                ),
              ),
              const SizedBox(height: 16),
              QrImageView(
                data: _storeUrl,
                size: 220,
                backgroundColor: Colors.white,
              ),
              const SizedBox(height: 8),
              Text(
                _storeHost,
                style: GoogleFonts.anekBangla(fontSize: 14, color: _primary),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _shareLink();
                  },
                  icon: const Icon(Icons.share),
                  label: Text(
                    'শেয়ার করুন',
                    style: GoogleFonts.anekBangla(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Tools
  // ---------------------------------------------------------------------------

  void _comingSoon() => showTextToast('শীঘ্রই আসছে');

  Future<void> _push(Widget screen) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
    if (mounted) _load();
  }

  List<_ToolData> get _tools => [
        _ToolData(
          Icons.settings_outlined,
          'স্টোর সেটিংস',
          () => _push(StoreSettingsScreen(initialShopName: _shopName)),
        ),
        _ToolData(
          Icons.inventory_2_outlined,
          'অনলাইন প্রোডাক্ট',
          () => _push(const OnlineProductsScreen()),
        ),
        _ToolData(
          Icons.receipt_long_outlined,
          'অর্ডার লিস্ট',
          () => _push(const OrderListScreen()),
        ),
        _ToolData(Icons.palette_outlined, 'থিমস', _comingSoon),
        _ToolData(Icons.language, 'নিজস্ব ডোমেইন', _comingSoon),
        _ToolData(
          Icons.local_shipping_outlined,
          'ডেলিভারি মাধ্যম',
          _comingSoon,
        ),
        _ToolData(
          Icons.phone_android,
          'অ্যাপ বিল্ড করুন',
          _comingSoon,
        ),
        _ToolData(Icons.star_outline, 'ফিচারড পণ্য', _comingSoon),
        _ToolData(
          Icons.campaign_outlined,
          'মার্কেটিং & SEO',
          () => _push(const MarketingScreen()),
        ),
        _ToolData(Icons.policy_outlined, 'শপ পলিসি', _comingSoon),
        _ToolData(Icons.verified_user_outlined, 'ফ্রড চেক', _comingSoon),
        _ToolData(Icons.local_offer_outlined, 'প্রোমো কোড', _comingSoon),
        _ToolData(Icons.tune, 'কাস্টমাইজেশন', _comingSoon),
      ];

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorPalette.gray100,
      appBar: GradientAppBar(
        showBackButton: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _shopName ?? 'হালখাতা ম্যানেজার',
              style: GoogleFonts.anekBangla(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            Text(
              'অনলাইন শপ',
              style: GoogleFonts.anekBangla(
                fontSize: 12,
                color: Colors.black54,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.notifications_outlined,
              color: Colors.black87,
            ),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        color: _primary,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            _buildHero(),
            const SizedBox(height: 16),
            _buildStats(),
            const SizedBox(height: 16),
            _buildTools(),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _buildHero() {
    return _Card(
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: ColorPalette.blue100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.storefront, color: _primary, size: 30),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _shopName ?? 'আমার দোকান',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.anekBangla(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: ColorPalette.gray900,
                      ),
                    ),
                    Text(
                      _storeHost,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.anekBangla(
                        fontSize: 14,
                        color: _primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _StatusChip(isLive: _isLive),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, color: ColorPalette.gray200),
          ),
          Row(
            children: [
              _HeroAction(
                icon: Icons.language,
                label: 'ওয়েবসাইট',
                onTap: _openWebsite,
              ),
              _HeroAction(
                icon: Icons.copy_outlined,
                label: 'লিংক কপি',
                onTap: _copyLink,
              ),
              _HeroAction(
                icon: Icons.qr_code_2,
                label: 'QR কোড',
                onTap: _showQr,
              ),
              _HeroAction(
                icon: Icons.message_outlined,
                label: 'মেসেজ',
                onTap: _shareLink,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStats() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'অ্যাকটিভ অর্ডার',
                icon: Icons.shopping_bag_outlined,
                value: NumberFormatter.formatIntToBengali(_activeOrders),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                label: 'অনলাইন প্রোডাক্ট',
                icon: Icons.inventory_2_outlined,
                value: NumberFormatter.formatIntToBengali(_onlineProducts),
                onTap: () => _push(const OnlineProductsScreen()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'আয় করেছেন',
                icon: Icons.account_balance_wallet_outlined,
                value: NumberFormatter.formatCurrencyInt(_earnings),
                valueColor: _primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                label: 'ওয়েবসাইট ভিজিট',
                icon: Icons.visibility_outlined,
                value: NumberFormatter.formatIntToBengali(_visits),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTools() {
    final tools = _tools;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'স্টোর টুলস',
                  style: GoogleFonts.anekBangla(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: ColorPalette.gray900,
                  ),
                ),
              ),
              Text(
                '${NumberFormatter.formatIntToBengali(tools.length)}টি ফিচার',
                style: GoogleFonts.anekBangla(
                  fontSize: 12,
                  color: ColorPalette.gray500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: tools.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.95,
            ),
            itemBuilder: (_, i) => _ToolTile(data: tools[i]),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Widgets
// =============================================================================

class _ToolData {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _ToolData(this.icon, this.label, this.onTap);
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ColorPalette.gray200),
      ),
      child: child,
    );
  }
}

class _StatusChip extends StatelessWidget {
  final bool isLive;
  const _StatusChip({required this.isLive});

  @override
  Widget build(BuildContext context) {
    final color = isLive ? ColorPalette.blue600 : ColorPalette.gray500;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isLive ? ColorPalette.blue100 : ColorPalette.gray100,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            isLive ? 'লাইভ' : 'অফলাইন',
            style: GoogleFonts.anekBangla(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _HeroAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: ColorPalette.blue50,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: ColorPalette.blue600, size: 22),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                style: GoogleFonts.anekBangla(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: ColorPalette.gray800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final String value;
  final Color? valueColor;
  final VoidCallback? onTap;

  const _StatCard({
    required this.label,
    required this.icon,
    required this.value,
    this.valueColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ColorPalette.gray200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: GoogleFonts.anekBangla(
                        fontSize: 13,
                        color: ColorPalette.gray600,
                      ),
                    ),
                  ),
                  Icon(icon, size: 20, color: ColorPalette.blue600),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: GoogleFonts.anekBangla(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: valueColor ?? ColorPalette.gray900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolTile extends StatelessWidget {
  final _ToolData data;
  const _ToolTile({required this.data});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ColorPalette.gray50,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: data.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(data.icon, color: ColorPalette.blue600, size: 22),
              ),
              const SizedBox(height: 8),
              Text(
                data.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.anekBangla(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: ColorPalette.gray800,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
