import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/config/online_shop_config.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/functions/toast.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/online_store.dart';
import 'package:wavezly/screens/marketing/marketing_screen.dart';
import 'package:wavezly/screens/online_shop/online_products_screen.dart';
import 'package:wavezly/screens/online_shop/order_list_screen.dart';
import 'package:wavezly/screens/online_shop/store_settings_screen.dart';
import 'package:wavezly/services/app_lock_service.dart';
import 'package:wavezly/services/dashboard_service.dart';
import 'package:wavezly/services/online_store_service.dart';
import 'package:wavezly/services/product_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/widgets/hk/hk_icon.dart';

/// অনলাইন শপ tab (report §3.12): banner with the store URL and status,
/// plain 2×2 figures, three link actions and 2-column tool tiles.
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

  /// Optional banner art; the placeholder is drawn until it is bundled.
  static const String bannerAsset = 'assets/banners/online_shop.png';

  // Drawn sizes measured on the reference (dp).
  static const double bannerHeight = 118;
  static const double actionRowHeight = 65;
  static const double toolTileHeight = 86;
  static const double toolIconSize = 40;

  @override
  State<OnlineShopDashboard> createState() => _OnlineShopDashboardState();
}

class _OnlineShopDashboardState extends State<OnlineShopDashboard> {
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

  AppStrings get _s => AppStrings.maybeOf(context);

  String? get _userId => SupabaseConfig.client.auth.currentUser?.id;
  String get _storeHost => _store != null
      ? '${_store!.slug}.$kOnlineStoreDomain'
      : onlineStoreHost(_shopName, _userId);
  String get _storeUrl => _store != null
      ? onlineStoreUrlForSlug(_store!.slug)
      : 'https://$_storeHost';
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
    final failed = _s.shopWebsiteOpenFailed;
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
    if (!ok) showTextToast(failed);
  }

  Future<void> _copyLink() async {
    final copied = _s.shopLinkCopied;
    await Clipboard.setData(ClipboardData(text: _storeUrl));
    showTextToast(copied);
  }

  Future<void> _shareLink() async {
    final text = _s.shopShareText(_shopName ?? _s.shopDefaultName, _storeUrl);
    await AppLockService.instance.runWithoutLock(
      () => SharePlus.instance.share(ShareParams(text: text)),
    );
  }

  void _showQr() {
    final s = _s;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: ColorPalette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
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
              Text(s.shopQrTitle, style: HkText.title.copyWith(fontSize: 18)),
              const SizedBox(height: 4),
              Text(
                s.shopQrBody,
                textAlign: TextAlign.center,
                style: HkText.body
                    .copyWith(fontSize: 13, color: ColorPalette.gray500),
              ),
              const SizedBox(height: 16),
              QrImageView(
                data: _storeUrl,
                size: 220,
                backgroundColor: ColorPalette.surface,
              ),
              const SizedBox(height: 8),
              Text(
                _storeHost,
                style: HkText.body.copyWith(color: ColorPalette.primary),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: HkSize.button,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: ColorPalette.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(HkRadius.button),
                    ),
                  ),
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _shareLink();
                  },
                  icon: const Icon(Icons.share),
                  label: Text(s.shopShare, style: HkText.button),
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

  void _comingSoon() => showTextToast(_s.shopComingSoon);

  Future<void> _push(Widget screen) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
    if (mounted) _load();
  }

  List<_ToolData> _tools(AppStrings s) => [
        _ToolData(HkIcons.storeMessage, s.shopMessage, _shareLink),
        _ToolData(
          HkIcons.storeSettings,
          s.storeSettings,
          () => _push(StoreSettingsScreen(initialShopName: _shopName)),
        ),
        _ToolData(
          HkIcons.onlineProducts,
          s.shopOnlineProducts,
          () => _push(const OnlineProductsScreen()),
        ),
        _ToolData(
          HkIcons.orderList,
          s.shopOrderList,
          () => _push(const OrderListScreen()),
        ),
        _ToolData(HkIcons.themes, s.shopThemes, _comingSoon),
        _ToolData(HkIcons.customDomain, s.shopCustomDomain, _comingSoon),
        _ToolData(HkIcons.deliveryPartners, s.shopDelivery, _comingSoon),
        _ToolData(HkIcons.appBuild, s.shopAppBuild, _comingSoon),
        _ToolData(HkIcons.featuredProducts, s.shopFeatured, _comingSoon),
        _ToolData(
          HkIcons.marketingSeo,
          s.shopMarketing,
          () => _push(const MarketingScreen()),
        ),
        _ToolData(HkIcons.shopPolicy, s.shopPolicy, _comingSoon),
        _ToolData(HkIcons.fraudCheck, s.shopFraudCheck, _comingSoon),
        _ToolData(HkIcons.promoCode, s.shopPromoCode, _comingSoon),
        _ToolData(HkIcons.customization, s.shopCustomization, _comingSoon),
      ];

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.maybeOf(context);
    final tools = _tools(s);
    return Scaffold(
      // The shared tab header comes from MainNavigation.
      backgroundColor: ColorPalette.canvas,
      body: RefreshIndicator(
        color: ColorPalette.primary,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            HkSpace.screenMargin,
            HkSpace.screenMargin,
            HkSpace.screenMargin,
            HkSpace.screenMargin,
          ),
          children: [
            _buildBanner(s),
            const SizedBox(height: 16),
            const _Rule(),
            _buildStats(s),
            const _Rule(),
            _buildActions(s),
            const _Rule(),
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: tools.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                mainAxisExtent: OnlineShopDashboard.toolTileHeight,
              ),
              itemBuilder: (_, i) => _ToolTile(data: tools[i]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBanner(AppStrings s) {
    return HkBannerSlot(
      height: OnlineShopDashboard.bannerHeight,
      asset: OnlineShopDashboard.bannerAsset,
      semanticLabel: s.shopBannerTitle,
      placeholder: _ShopBannerPlaceholder(
        title: s.shopBannerTitle,
        body: s.shopBannerBody,
      ),
      overlay: Align(
        alignment: Alignment.bottomLeft,
        child: _StoreLinkStrip(
          host: _storeHost,
          isLive: _isLive,
          liveLabel: s.shopLive,
          offlineLabel: s.shopOffline,
          onTap: _copyLink,
        ),
      ),
    );
  }

  Widget _buildStats(AppStrings s) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 12, 6, 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _StatCell(
                  label: s.shopActiveOrders,
                  value: NumberFormatter.formatIntToBengali(_activeOrders),
                ),
              ),
              Expanded(
                child: _StatCell(
                  label: s.shopOnlineProducts,
                  value: NumberFormatter.formatIntToBengali(_onlineProducts),
                  onTap: () => _push(const OnlineProductsScreen()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StatCell(
                  label: s.shopEarnings,
                  value: formatTaka(_earnings),
                ),
              ),
              Expanded(
                child: _StatCell(
                  label: s.shopVisits,
                  value: NumberFormatter.formatIntToBengali(_visits),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActions(AppStrings s) {
    return Container(
      height: OnlineShopDashboard.actionRowHeight + 20,
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          _LinkAction(
            icon: Icons.language,
            label: s.shopWebsite,
            onTap: _openWebsite,
          ),
          _LinkAction(
            icon: Icons.copy_outlined,
            label: s.shopCopyLink,
            onTap: _copyLink,
          ),
          _LinkAction(
            icon: Icons.qr_code_2,
            label: s.shopQrCode,
            onTap: _showQr,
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
  final HkIcons icon;
  final String label;
  final VoidCallback onTap;
  const _ToolData(this.icon, this.label, this.onTap);
}

class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, thickness: 1, color: ColorPalette.gray200);
}

/// Amber banner with Halkhata's own copy, shown until banner art exists.
/// The bottom 40dp stay clear for the store link strip.
class _ShopBannerPlaceholder extends StatelessWidget {
  const _ShopBannerPlaceholder({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: ColorPalette.appBarGradient),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 40),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HkText.title.copyWith(fontSize: 18, height: 1.3),
                  ),
                  Text(
                    body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: HkText.body.copyWith(
                      fontSize: 12,
                      height: 1.3,
                      color: ColorPalette.gray800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const HkIcon(
              HkIcons.navShopFilled,
              size: 48,
              color: ColorPalette.gray900,
            ),
          ],
        ),
      ),
    );
  }
}

/// The store URL and the লাইভ/অফলাইন pill, on a light strip at the bottom
/// of the banner. Tapping it copies the link; the tap area is 48dp tall.
class _StoreLinkStrip extends StatelessWidget {
  const _StoreLinkStrip({
    required this.host,
    required this.isLive,
    required this.liveLabel,
    required this.offlineLabel,
    required this.onTap,
  });

  final String host;
  final bool isLive;
  final String liveLabel;
  final String offlineLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 3, 4, 3),
          decoration: BoxDecoration(
            color: ColorPalette.surface.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(HkRadius.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  host,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: HkText.body.copyWith(
                    fontSize: 12,
                    height: 1.3,
                    color: ColorPalette.primary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _StatusPill(
                isLive: isLive,
                label: isLive ? liveLabel : offlineLabel,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final bool isLive;
  final String label;
  const _StatusPill({required this.isLive, required this.label});

  @override
  Widget build(BuildContext context) {
    final color = isLive ? ColorPalette.success : ColorPalette.gray500;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      decoration: BoxDecoration(
        color: isLive
            ? ColorPalette.success.withValues(alpha: 0.12)
            : ColorPalette.gray100,
        borderRadius: BorderRadius.circular(HkRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: HkText.body.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              height: 1.4,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// One figure: a 16sp grey label over an 18sp value, no card.
class _StatCell extends StatelessWidget {
  const _StatCell({required this.label, required this.value, this.onTap});

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(HkRadius.chip),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: HkText.body.copyWith(
                fontSize: 16,
                height: 1.6,
                color: ColorPalette.gray500,
              ),
            ),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: HkText.body.copyWith(fontSize: 18, height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}

/// ওয়েবসাইট / লিংক কপি / QR কোড: a 26dp icon over a 16sp label.
class _LinkAction extends StatelessWidget {
  const _LinkAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(HkRadius.card),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 26, color: ColorPalette.gray800),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: HkText.body.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// White tool tile with a soft shadow: a 40dp icon over a 16sp label.
class _ToolTile extends StatelessWidget {
  final _ToolData data;
  const _ToolTile({required this.data});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(HkRadius.card);
    return Semantics(
      button: true,
      label: data.label,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ColorPalette.surface,
          borderRadius: radius,
          boxShadow: ColorPalette.cardShadow,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: data.onTap,
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  HkIcon(
                    data.icon,
                    size: OnlineShopDashboard.toolIconSize,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    data.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: HkText.body.copyWith(
                      fontSize: 16,
                      height: 1.3,
                      color: ColorPalette.gray700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
