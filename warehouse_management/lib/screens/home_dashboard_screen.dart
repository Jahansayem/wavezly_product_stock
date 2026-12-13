import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/config/online_shop_config.dart';
import 'package:wavezly/functions/toast.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/app_permission.dart';
import 'package:wavezly/screens/add_product_screen.dart';
import 'package:wavezly/screens/app_training_screen.dart';
import 'package:wavezly/screens/bakirkhata.dart';
import 'package:wavezly/screens/cashbox_screen_v2.dart';
import 'package:wavezly/screens/contacts/contacts_screen.dart';
import 'package:wavezly/screens/expense_management_screen_v3.dart';
import 'package:wavezly/screens/expiry_handling_screen.dart';
import 'package:wavezly/screens/marketing/marketing_screen.dart';
import 'package:wavezly/screens/printer/printer_screen.dart';
import 'package:wavezly/screens/product_list_screen.dart';
import 'package:wavezly/screens/profile_edit_screen.dart';
import 'package:wavezly/screens/purchase_book_screen.dart';
import 'package:wavezly/screens/recycle_bin_screen.dart';
import 'package:wavezly/screens/reports_page.dart';
import 'package:wavezly/screens/sales_book_screen.dart';
import 'package:wavezly/screens/sales_screen.dart';
import 'package:wavezly/screens/select_product_buying_screen.dart';
import 'package:wavezly/screens/stock_book_screen_v2.dart';
import 'package:wavezly/screens/subscription_screen.dart';
import 'package:wavezly/screens/user_list_screen_v1.dart';
import 'package:wavezly/screens/warranty/warranty_list_screen.dart';
import 'package:wavezly/models/subscription_purchase.dart';
import 'package:wavezly/services/popup_coordinator.dart';
import 'package:wavezly/services/subscription_purchase_service.dart';
import 'package:wavezly/services/app_lock_service.dart';
import 'package:wavezly/services/dashboard_service.dart';
import 'package:wavezly/services/onboarding_progress_service.dart';
import 'package:wavezly/services/online_store_service.dart';
import 'package:wavezly/services/permission_service.dart';
import 'package:wavezly/services/user_service.dart';
import 'package:wavezly/sync/sync_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/screens/training/training_slot_booking_screen.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/utils/support_launcher.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/widgets/hk/hk_icon.dart';
import 'package:wavezly/widgets/permission_gate.dart';

/// হোম tab body. The header is shared by all tabs and lives in
/// MainNavigation (see `HomeHeaderBar`).
///
/// Block order (report §3.1): demo-shop banner → onboarding progress →
/// summary → promo carousel → কেনা / বেচা → খাতা সমূহ → আপনার ব্যবসার জন্য →
/// অন্যান্য → live chat.
class HomeDashboardScreen extends StatefulWidget {
  final Function(int)? onNavTap;
  final int? refreshToken;
  final DashboardSummary? initialSummary;
  final String? initialShopName;

  /// Starts a data backup through the shared header (onboarding step).
  final VoidCallback? onBackupRequested;

  const HomeDashboardScreen({
    super.key,
    this.onNavTap,
    this.refreshToken,
    this.initialSummary,
    this.initialShopName,
    this.onBackupRequested,
  });

  @override
  State<HomeDashboardScreen> createState() => _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends State<HomeDashboardScreen> {
  static const String _demoDismissedKey = 'home_demo_shop_dismissed';

  final DashboardService _dashboardService = DashboardService();
  final SyncService _syncService = SyncService();
  final OnboardingProgressService _onboardingService =
      OnboardingProgressService();

  DashboardSummary? _summary;
  bool _isLoading = false; // Local-first: no loader on first paint
  bool _isDayView = true;
  StreamSubscription<void>? _dashboardRefreshSub;
  bool _isRefreshingFromServer = false;
  OnboardingProgress? _onboarding;

  /// Null until read from prefs, so the banner never flashes in.
  bool? _demoDismissed;
  bool _openingDemo = false;

  void _onAccessChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    PermissionService.instance.accessNotifier.addListener(_onAccessChanged);

    // Sync pulls and realtime changes update local data: recompute the
    // figures from local SQLite (no new sync, so this cannot loop).
    _dashboardRefreshSub = _syncService.onDashboardRefresh.listen((_) {
      _reloadLocalSummary();
      _loadOnboarding();
    });

    if (widget.initialSummary != null) {
      _summary = widget.initialSummary;
      _loadDashboardData(silent: true);
    } else {
      _loadFromCacheThenRefresh();
    }
    _loadDemoBannerState();
    _loadOnboarding();
  }

  /// Load from persistent cache first (instant), then refresh from DB/remote.
  Future<void> _loadFromCacheThenRefresh() async {
    try {
      final cachedSummary = await _dashboardService.getCachedSummary();
      if (cachedSummary != null && mounted) {
        setState(() => _summary = cachedSummary);
      }
    } catch (e) {
      debugPrint('Cache load error: $e');
    }
    _loadDashboardData(silent: true);
  }

  @override
  void didUpdateWidget(HomeDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken) {
      _loadDashboardData(silent: true);
      _loadOnboarding();
    }
  }

  @override
  void dispose() {
    PermissionService.instance.accessNotifier.removeListener(_onAccessChanged);
    _dashboardRefreshSub?.cancel();
    super.dispose();
  }

  void _applySummary(DashboardSummary summary) {
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _isLoading = false;
    });
    _maybeShowLaunchPopup();
  }

  bool _launchPopupRequested = false;

  /// Home has its first figures: let the coordinator show at most one
  /// launch popup (notification permission, promo or rating).
  void _maybeShowLaunchPopup() {
    if (_launchPopupRequested) return;
    _launchPopupRequested = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(PopupCoordinator.instance.maybeShow(context));
    });
  }

  /// Recompute from local SQLite only.
  Future<void> _reloadLocalSummary() async {
    try {
      _applySummary(await _dashboardService.getSummary());
    } catch (e) {
      debugPrint('Dashboard local reload error: $e');
    }
  }

  /// Pull from the server, then show the refreshed figures.
  Future<void> _refreshFromServer() async {
    if (_isRefreshingFromServer) return;
    _isRefreshingFromServer = true;
    try {
      _applySummary(await _dashboardService.refreshFromServer());
    } catch (e) {
      debugPrint('Dashboard server refresh error: $e');
    } finally {
      _isRefreshingFromServer = false;
    }
    await _loadOnboarding();
  }

  Future<void> _loadDashboardData({bool silent = false}) async {
    if (!silent) setState(() => _isLoading = true);
    try {
      _applySummary(await _dashboardService.getSummary());
    } catch (e) {
      debugPrint('Dashboard load error: $e');
      if (mounted) setState(() => _isLoading = false);
    }
    unawaited(_refreshFromServer());
  }

  Future<void> _loadOnboarding() async {
    try {
      final progress = await _onboardingService.load();
      if (mounted) setState(() => _onboarding = progress);
    } catch (e) {
      debugPrint('Onboarding progress error: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Demo shop banner
  // ---------------------------------------------------------------------------

  Future<void> _loadDemoBannerState() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(
          () => _demoDismissed = prefs.getBool(_demoDismissedKey) ?? false);
    }
  }

  Future<void> _dismissDemoBanner() async {
    setState(() => _demoDismissed = true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_demoDismissedKey, true);
  }

  /// Opens the user's own online store; without a saved store, the
  /// অনলাইন শপ tab (where it is set up).
  Future<void> _openDemoShop() async {
    if (_openingDemo) return;
    _openingDemo = true;
    try {
      final store = await OnlineStoreService().fetchMyStore();
      if (store == null) {
        widget.onNavTap?.call(0);
        return;
      }
      final ok = await AppLockService.instance.runWithoutLock(() async {
        try {
          return await launchUrl(
            Uri.parse(onlineStoreUrlForSlug(store.slug)),
            mode: LaunchMode.externalApplication,
          );
        } catch (_) {
          return false;
        }
      });
      if (!ok && mounted) {
        showTextToast(AppStrings.of(context).homeDemoShopFailed);
      }
    } catch (e) {
      debugPrint('Demo shop open error: $e');
      widget.onNavTap?.call(0);
    } finally {
      _openingDemo = false;
    }
  }

  // ---------------------------------------------------------------------------
  // Navigation helpers
  // ---------------------------------------------------------------------------

  // Keeps home snackbars above the bottom nav bar.
  static const EdgeInsets _snackBarMargin = EdgeInsets.fromLTRB(16, 0, 16, 16);

  void _showNoPermission() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: _snackBarMargin,
          backgroundColor: ColorPalette.gray800,
          duration: const Duration(seconds: 2),
          content: Text(
            AppStrings.of(context).homeNoPermission,
            style: HkText.body.copyWith(color: Colors.white),
          ),
        ),
      );
  }

  void _showComingSoon(String feature) {
    final strings = AppStrings.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: ColorPalette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(HkRadius.card)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.hourglass_top_rounded,
                  size: 40, color: ColorPalette.appBarEnd),
              const SizedBox(height: 12),
              Text(strings.comingSoonTitle,
                  style: HkText.title.copyWith(fontSize: 18)),
              const SizedBox(height: 8),
              Text(
                strings.comingSoonBody(feature),
                textAlign: TextAlign.center,
                style: HkText.body.copyWith(color: ColorPalette.gray600),
              ),
              const SizedBox(height: 16),
              HkPrimaryButton(
                label: strings.ok,
                onPressed: () => Navigator.pop(sheetContext),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _push(Widget screen) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
    if (mounted) {
      _reloadLocalSummary();
      _loadOnboarding();
    }
  }

  Future<void> _openPurchase() => _push(const PermissionGate(
      permission: AppPermission.purchase, child: SelectProductBuyingScreen()));

  int _salesSessionToken = 0;

  Future<void> _openSell() async {
    _salesSessionToken++;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (routeContext) => PermissionGate(
          permission: AppPermission.sell,
          child: SalesScreen(
            onBackPressed: () => Navigator.of(routeContext).maybePop(),
            onSaleCompleted: _reloadLocalSummary,
            salesSessionToken: _salesSessionToken,
          ),
        ),
      ),
    );
    if (mounted) {
      _reloadLocalSummary();
      _loadOnboarding();
    }
  }

  Future<void> _openProfileEdit() async {
    final profile = await UserService().getCurrentUserProfile();
    if (!mounted) return;
    if (profile == null) {
      showTextToast(AppStrings.of(context).profileNotReady);
      return;
    }
    await _push(ProfileEditScreen(initialProfile: profile));
  }

  Future<void> _openSlotBooking() async {
    await openTrainingSlotBooking(context);
    if (mounted) _loadOnboarding();
  }

  void _onOnboardingAction(OnboardingStep step) {
    switch (step) {
      case OnboardingStep.trainingCall:
        _openSlotBooking();
      case OnboardingStep.firstProduct:
        if (!PermissionGate.allows(permission: AppPermission.stock)) {
          return _showNoPermission();
        }
        _push(const AddProductScreen());
      case OnboardingStep.firstSale:
        if (!PermissionService.instance.can(AppPermission.sell)) {
          return _showNoPermission();
        }
        _openSell();
      case OnboardingStep.firstDue:
        _push(const PermissionGate(
            permission: AppPermission.dueBook, child: CustomersPage()));
      case OnboardingStep.shopProfile:
        _openProfileEdit();
      case OnboardingStep.backup:
        widget.onBackupRequested?.call();
    }
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  /// A section tile, or null when the user may not open it.
  HkTile? _tile(
    HkIcons icon,
    String label,
    VoidCallback onTap, {
    AppPermission? permission,
    bool ownerOnly = false,
  }) {
    if (!PermissionGate.allows(permission: permission, ownerOnly: ownerOnly)) {
      return null;
    }
    return HkTile(
      icon: HkIcon(icon, size: HkTile.defaultIconSize),
      label: label,
      onTap: onTap,
    );
  }

  Widget _section(String title, List<HkTile?> tiles, String key) {
    final visible = tiles.whereType<HkTile>().toList();
    if (visible.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: HkSpace.gap),
      child: HkSectionCard(key: ValueKey(key), title: title, tiles: visible),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final onboarding = _onboarding;
    final showOnboarding = onboarding != null && !onboarding.isComplete;

    return Scaffold(
      body: RefreshIndicator(
        color: ColorPalette.primary,
        onRefresh: _refreshFromServer,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(HkSpace.screenMargin, HkSpace.gap,
              HkSpace.screenMargin, HkSpace.gap),
          children: [
            // (1) Demo shop
            if (_demoDismissed == false) ...[
              _DemoShopBanner(
                key: const ValueKey('home-demo-shop'),
                onTap: _openDemoShop,
                onClose: _dismissDemoBanner,
              ),
              const SizedBox(height: HkSpace.gap),
            ],
            // (2) Onboarding progress
            if (showOnboarding) ...[
              _OnboardingCard(
                key: const ValueKey('home-onboarding'),
                progress: onboarding,
                onAction: _onOnboardingAction,
              ),
              const SizedBox(height: HkSpace.gap),
            ],
            // (3) Summary
            _SummaryCard(
              key: const ValueKey('home-summary'),
              summary: _summary,
              isLoading: _isLoading,
              isDayView: _isDayView,
              onToggleView: (isDay) => setState(() => _isDayView = isDay),
            ),
            const SizedBox(height: HkSpace.gap),
            // (4) Promo carousel
            _PromoCarousel(
              key: const ValueKey('home-promo'),
              slides: [
                _OfferSlide(onTap: () => _push(const SubscriptionScreen())),
              ],
            ),
            const SizedBox(height: HkSpace.gap),
            // (5) কেনা / বেচা
            Row(
              key: const ValueKey('home-buy-sell'),
              children: [
                Expanded(
                  child: _ActionTile(
                    icon: HkIcons.buy,
                    label: s.buyTitle,
                    locked:
                        !PermissionService.instance.can(AppPermission.purchase),
                    onTap: _openPurchase,
                    onLockedTap: _showNoPermission,
                  ),
                ),
                const SizedBox(width: HkSpace.gap),
                Expanded(
                  child: _ActionTile(
                    icon: HkIcons.sell,
                    label: s.homeSell,
                    locked: !PermissionService.instance.can(AppPermission.sell),
                    onTap: _openSell,
                    onLockedTap: _showNoPermission,
                  ),
                ),
              ],
            ),
            // (6) খাতা সমূহ
            _section(
                s.homeBooksSection,
                [
                  _tile(HkIcons.buyLedger, s.purchaseBookTitle,
                      () => _push(const PurchaseBookScreen()),
                      permission: AppPermission.purchase),
                  _tile(HkIcons.sellLedger, s.salesBookTitle,
                      () => _push(const SalesBookScreen()),
                      permission: AppPermission.sell),
                  _tile(HkIcons.dueLedger, s.homeDueBook,
                      () => _push(const CustomersPage()),
                      permission: AppPermission.dueBook),
                  _tile(HkIcons.expenseLedger, s.homeExpenseBook,
                      () => _push(const ExpenseManagementScreenV3()),
                      permission: AppPermission.expense),
                ],
                'home-books'),
            // (7) আপনার ব্যবসার জন্য
            _section(
                s.homeBusinessSection,
                [
                  _tile(HkIcons.expiredProducts, s.homeExpiredProducts,
                      () => _push(const ExpiryHandlingScreen()),
                      permission: AppPermission.stock),
                  _tile(HkIcons.stock, s.homeStockBook,
                      () => _push(const StockBookScreenV2()),
                      permission: AppPermission.stock),
                  _tile(HkIcons.topup, s.homeTopUp,
                      () => _showComingSoon(s.homeTopUp)),
                  _tile(HkIcons.businessReport, s.homeBusinessReport,
                      () => _push(const ReportsPage()),
                      permission: AppPermission.reports),
                ],
                'home-business'),
            // (8) অন্যান্য
            _section(
                s.homeOtherSection,
                [
                  _tile(HkIcons.cashbox, s.homeCashbox,
                      () => _push(const CashboxScreenV2()),
                      permission: AppPermission.cashbox),
                  _tile(HkIcons.productList, s.productListTitle,
                      () => _push(const ProductListScreen()),
                      permission: AppPermission.stock),
                  _tile(HkIcons.warranty, s.homeWarranty,
                      () => _push(const WarrantyListScreen()),
                      permission: AppPermission.sell),
                  _tile(HkIcons.marketing, s.homeMarketing,
                      () => _push(const MarketingScreen())),
                  _tile(HkIcons.contacts, s.homeContacts,
                      () => _push(const ContactsScreen())),
                  _tile(HkIcons.appAccess, s.homeAppAccess,
                      () => _push(const UserListScreenV1()),
                      ownerOnly: true),
                  _tile(HkIcons.printer, s.homePrinter,
                      () => _push(const PrinterScreen())),
                  _tile(HkIcons.capital, s.homeCapital,
                      () => _showComingSoon(s.homeCapital)),
                  _tile(HkIcons.appTraining, s.homeAppTraining,
                      () => _push(const AppTrainingScreen())),
                  _tile(HkIcons.growthPartner, s.homeGrowthPartner,
                      () => _showComingSoon(s.homeGrowthPartner)),
                  _tile(HkIcons.recycleBin, s.homeRecycleBin,
                      () => _push(const RecycleBinScreen())),
                ],
                'home-other'),
            const SizedBox(height: HkSpace.gap),
            // (9) Live chat
            _LiveChatCard(
              key: const ValueKey('home-live-chat'),
              onTap: () => SupportLauncher.openSupportChat(context),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// Shared card shell
// ============================================================================

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: ColorPalette.surface,
        borderRadius: BorderRadius.circular(HkRadius.card),
        boxShadow: ColorPalette.cardShadow,
      ),
      child: child,
    );
  }
}

// ============================================================================
// (1) Demo shop banner
// ============================================================================

class _DemoShopBanner extends StatelessWidget {
  const _DemoShopBanner(
      {super.key, required this.onTap, required this.onClose});

  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final radius = BorderRadius.circular(HkRadius.card);
    return Material(
      color: ColorPalette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: ColorPalette.primary),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: HkSize.minTap,
        child: Row(
          children: [
            const SizedBox(width: HkSize.minTap),
            Expanded(
              child: InkWell(
                onTap: onTap,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.visibility_outlined,
                        size: 24, color: ColorPalette.primary),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        s.homeDemoShop,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            HkText.stat.copyWith(color: ColorPalette.primary),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: s.homeDemoShopClose,
              onPressed: onClose,
              constraints: const BoxConstraints.tightFor(
                  width: HkSize.minTap, height: HkSize.minTap),
              padding: EdgeInsets.zero,
              icon: const Icon(Icons.cancel_outlined,
                  size: 26, color: ColorPalette.primary),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// (2) Onboarding progress
// ============================================================================

class _OnboardingCard extends StatefulWidget {
  const _OnboardingCard({
    super.key,
    required this.progress,
    required this.onAction,
  });

  final OnboardingProgress progress;
  final ValueChanged<OnboardingStep> onAction;

  @override
  State<_OnboardingCard> createState() => _OnboardingCardState();
}

class _OnboardingCardState extends State<_OnboardingCard> {
  final PageController _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final steps = widget.progress.remaining;
    final percent = widget.progress.percent;
    final page = _page.clamp(0, steps.length - 1);

    return _Card(
      padding: const EdgeInsets.fromLTRB(
          HkSpace.cardPadding, 10, HkSpace.cardPadding, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.homeOnboardingIntro,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: HkText.body.copyWith(height: 1.3),
          ),
          const SizedBox(height: 2),
          Text(
            s.homeOnboardingPercent(
                NumberFormatter.formatIntToBengali(percent)),
            style: HkText.stat.copyWith(color: ColorPalette.primary),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(HkRadius.pill),
            child: LinearProgressIndicator(
              value: percent / 100,
              minHeight: 8,
              backgroundColor: ColorPalette.gray100,
              valueColor:
                  const AlwaysStoppedAnimation(ColorPalette.appBarStart),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            // Room for a 2-line body and the padded 48dp button (140dp at
            // 1.0x, ~90dp of it text): grows with the system font.
            height: HkSize.grow(MediaQuery.textScalerOf(context), 140, 90),
            child: PageView.builder(
              controller: _controller,
              itemCount: steps.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) => _StepSlide(
                step: steps[i],
                onAction: () => widget.onAction(steps[i]),
              ),
            ),
          ),
          if (steps.length > 1) ...[
            const SizedBox(height: 8),
            _Dots(count: steps.length, index: page),
          ],
        ],
      ),
    );
  }
}

class _StepSlide extends StatelessWidget {
  const _StepSlide({required this.step, required this.onAction});

  final OnboardingStep step;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final (HkIcons icon, String title, String body, String action) =
        switch (step) {
      OnboardingStep.trainingCall => (
          HkIcons.consult,
          s.onboardingCallTitle,
          s.onboardingCallBody,
          s.slotBookButton,
        ),
      OnboardingStep.firstProduct => (
          HkIcons.productList,
          s.onboardingProductTitle,
          s.onboardingProductBody,
          s.onboardingProductAction,
        ),
      OnboardingStep.firstSale => (
          HkIcons.sell,
          s.onboardingSaleTitle,
          s.onboardingSaleBody,
          s.onboardingSaleAction,
        ),
      OnboardingStep.firstDue => (
          HkIcons.dueLedger,
          s.onboardingDueTitle,
          s.onboardingDueBody,
          s.onboardingDueAction,
        ),
      OnboardingStep.shopProfile => (
          HkIcons.shopSettings,
          s.onboardingProfileTitle,
          s.onboardingProfileBody,
          s.onboardingProfileAction,
        ),
      OnboardingStep.backup => (
          HkIcons.backup,
          s.onboardingBackupTitle,
          s.onboardingBackupBody,
          s.onboardingBackupAction,
        ),
    };

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: ColorPalette.canvas,
        borderRadius: BorderRadius.circular(HkRadius.card),
      ),
      child: Row(
        children: [
          HkIcon(icon, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HkText.stat),
                const SizedBox(height: 2),
                Text(
                  body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: HkText.body
                      .copyWith(fontSize: 13, color: ColorPalette.gray600),
                ),
                const SizedBox(height: 6),
                _SmallButton(label: action, onPressed: onAction),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Primary button drawn 36dp tall with a 48dp tap target.
class _SmallButton extends StatelessWidget {
  const _SmallButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: ColorPalette.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        tapTargetSize: MaterialTapTargetSize.padded,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HkRadius.button),
        ),
        textStyle: HkText.button,
      ),
      child: Text(label, maxLines: 1),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          Container(
            width: 6,
            height: 6,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color:
                  i == index ? ColorPalette.appBarStart : ColorPalette.gray300,
            ),
          ),
      ],
    );
  }
}

// ============================================================================
// (3) Summary card
// ============================================================================

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    super.key,
    this.summary,
    required this.isLoading,
    required this.isDayView,
    required this.onToggleView,
  });

  final DashboardSummary? summary;
  final bool isLoading;
  final bool isDayView;
  final ValueChanged<bool> onToggleView;

  String _taka(double? v) => isLoading ? '...' : formatTaka(v ?? 0);

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final sales = isDayView ? summary?.todaySales : summary?.monthSales;
    final expense = isDayView ? summary?.todayExpenses : summary?.monthExpenses;
    final stock = isLoading
        ? '...'
        : NumberFormatter.formatIntToBengali(summary?.stockCount ?? 0);

    return _Card(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Column(
        children: [
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                    child: _Stat(
                        label: s.homeBalance, value: _taka(summary?.balance))),
                const _VDivider(),
                Expanded(
                  child: _Stat(
                    label: isDayView ? s.homeTodaySales : s.homeMonthSales,
                    value: _taka(sales),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: _DayMonthToggle(
                      isDayView: isDayView,
                      onToggle: onToggleView,
                      dayLabel: s.homeDay,
                      monthLabel: s.homeMonth,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(
              height: 1,
              thickness: 1,
              indent: 8,
              endIndent: 8,
              color: ColorPalette.gray200),
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: _Stat(
                    label: isDayView ? s.homeTodayExpense : s.homeMonthExpense,
                    value: _taka(expense),
                  ),
                ),
                const _VDivider(),
                Expanded(
                  flex: 4,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      children: [
                        Text(s.homeDue, style: _Stat.labelStyle),
                        Row(
                          children: [
                            Expanded(
                              child: _DueValue(
                                label: s.homeDueGiven,
                                value: _taka(summary?.duesGiven),
                                color: ColorPalette.danger,
                              ),
                            ),
                            Expanded(
                              child: _DueValue(
                                label: s.homeDueTaken,
                                value: _taka(summary?.duesTaken),
                                color: ColorPalette.success,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const _VDivider(),
                Expanded(
                    flex: 3,
                    child: _Stat(label: s.homeStockCount, value: stock)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  static TextStyle get labelStyle => HkText.body.copyWith(height: 1.3);
  static TextStyle get valueStyle =>
      HkText.statSmall.copyWith(color: ColorPalette.gray700, height: 1.3);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: labelStyle),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, maxLines: 1, style: valueStyle),
          ),
        ],
      ),
    );
  }
}

class _DueValue extends StatelessWidget {
  const _DueValue({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label,
            style:
                HkText.body.copyWith(fontSize: 13, color: color, height: 1.3)),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value, maxLines: 1, style: _Stat.valueStyle),
        ),
      ],
    );
  }
}

class _VDivider extends StatelessWidget {
  const _VDivider();

  @override
  Widget build(BuildContext context) => const VerticalDivider(
        width: 1,
        thickness: 1,
        indent: 10,
        endIndent: 10,
        color: ColorPalette.gray200,
      );
}

/// দিন / মাস segments drawn 30dp tall, each in a 48dp tap area.
class _DayMonthToggle extends StatelessWidget {
  const _DayMonthToggle({
    required this.isDayView,
    required this.onToggle,
    required this.dayLabel,
    required this.monthLabel,
  });

  final bool isDayView;
  final ValueChanged<bool> onToggle;
  final String dayLabel;
  final String monthLabel;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ColorPalette.gray100,
        borderRadius: BorderRadius.circular(HkRadius.card),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _segment(dayLabel, isDayView, () => onToggle(true)),
          _segment(monthLabel, !isDayView, () => onToggle(false)),
        ],
      ),
    );
  }

  Widget _segment(String label, bool selected, VoidCallback onTap) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // 48dp tall gesture area around a 30dp drawn segment.
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Container(
            height: HkSize.chip,
            constraints: const BoxConstraints(minWidth: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: selected ? ColorPalette.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(HkRadius.card),
            ),
            child: Text(
              label,
              style: HkText.stat.copyWith(
                height: 1.1,
                color: selected ? Colors.white : ColorPalette.gray700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// (4) Promo carousel
// ============================================================================

class _PromoCarousel extends StatefulWidget {
  const _PromoCarousel({super.key, required this.slides});

  final List<Widget> slides;

  static const double height = 84;

  @override
  State<_PromoCarousel> createState() => _PromoCarouselState();
}

class _PromoCarouselState extends State<_PromoCarousel> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final slides = widget.slides;
    return Column(
      children: [
        SizedBox(
          // ~60dp of the slide is text: grows with the system font.
          height: HkSize.grow(
              MediaQuery.textScalerOf(context), _PromoCarousel.height, 60),
          child: slides.length == 1
              ? slides.single
              : PageView(
                  onPageChanged: (i) => setState(() => _page = i),
                  children: slides,
                ),
        ),
        if (slides.length > 1) ...[
          const SizedBox(height: 6),
          _Dots(count: slides.length, index: _page),
        ],
      ],
    );
  }
}

/// The OFFER banner, as one promo slide (flat brand amber).
///
/// The discount and price come from the featured lifetime plan, so the
/// banner matches what the subscription screen sells; offline (or with no
/// such plan) it shows the fixed text.
class _OfferSlide extends StatefulWidget {
  const _OfferSlide({required this.onTap});

  final VoidCallback onTap;

  /// Loaded once per app run.
  static Future<SubscriptionPlan?>? _offer;

  static Future<SubscriptionPlan?> _loadOffer() async {
    try {
      final catalog = await SubscriptionPurchaseService().loadCatalog();
      for (final plan in catalog.plans) {
        if (plan.isFeatured &&
            plan.originalPriceBdt != null &&
            plan.originalPriceBdt! > plan.priceBdt) {
          return plan;
        }
      }
    } catch (_) {
      // Offline or signed out: keep the fixed text.
    }
    return null;
  }

  @override
  State<_OfferSlide> createState() => _OfferSlideState();
}

class _OfferSlideState extends State<_OfferSlide> {
  SubscriptionPlan? _plan;

  @override
  void initState() {
    super.initState();
    (_OfferSlide._offer ??= _OfferSlide._loadOffer()).then((plan) {
      if (mounted && plan != null) setState(() => _plan = plan);
    });
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    final plan = _plan;
    final num discount =
        plan == null ? 2025 : plan.originalPriceBdt! - plan.priceBdt;
    final dark = ColorPalette.gray900;
    return Material(
      color: ColorPalette.appBarStart,
      borderRadius: BorderRadius.circular(HkRadius.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: dark,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'OFFER',
                            style: HkText.body.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              height: 1.4,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'নতুন বছর উপলক্ষে',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: HkText.body.copyWith(
                                fontWeight: FontWeight.w600, height: 1.3),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          formatTaka(discount),
                          style: HkText.title.copyWith(height: 1.3),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'ছাড়ে লাইফটাইম প্যাক',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: HkText.body.copyWith(height: 1.3),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      plan == null
                          ? 'সাথে থাকছে নিশ্চিত উপহার'
                          : AppStrings.maybeOf(context)
                              .homeOfferNowOnly(formatTaka(plan.priceBdt)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HkText.body.copyWith(
                          fontSize: 12,
                          color: ColorPalette.gray700,
                          height: 1.3),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: ColorPalette.surface,
                  borderRadius: BorderRadius.circular(HkRadius.button),
                ),
                child: Text('ট্যাপ করুন', style: HkText.button),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// (5) কেনা / বেচা
// ============================================================================

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.locked,
    required this.onTap,
    required this.onLockedTap,
  });

  static const double iconSize = 28;

  final HkIcons icon;
  final String label;
  final bool locked;
  final VoidCallback onTap;
  final VoidCallback onLockedTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: HkTile.heightFor(MediaQuery.textScalerOf(context),
          iconSize: iconSize),
      child: HkTile(
        style: HkTileStyle.filled,
        iconSize: iconSize,
        icon: locked
            ? const Icon(Icons.lock_outline,
                size: iconSize, color: ColorPalette.gray400)
            : HkIcon(icon, size: iconSize),
        label: label,
        onTap: locked ? onLockedTap : onTap,
      ),
    );
  }
}

// ============================================================================
// (9) Live chat
// ============================================================================

class _LiveChatCard extends StatelessWidget {
  const _LiveChatCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return _Card(
      padding: const EdgeInsets.fromLTRB(HkSpace.cardPadding, 6, 8, 6),
      child: Row(
        children: [
          const HkIcon(HkIcons.liveChat, size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.homeLiveChatLine1,
                  maxLines: 1,
                  style: HkText.body.copyWith(
                      fontSize: 13, color: ColorPalette.gray600, height: 1.3),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    s.homeLiveChatLine2,
                    maxLines: 1,
                    style: HkText.body.copyWith(height: 1.3),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _SmallButton(label: s.homeLiveChat, onPressed: onTap),
        ],
      ),
    );
  }
}
