import 'dart:async';

import 'package:wavezly/screens/recycle_bin_screen.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:wavezly/screens/bakirkhata.dart';
import 'package:wavezly/screens/cashbox_screen_v2.dart';
import 'package:wavezly/screens/expiry_handling_screen.dart';
import 'package:wavezly/screens/expense_management_screen_v3.dart';
import 'package:wavezly/screens/contacts/contacts_screen.dart';
import 'package:wavezly/screens/notifications_screen.dart';
import 'package:wavezly/screens/printer/printer_screen.dart';
import 'package:wavezly/screens/product_list_screen.dart';
import 'package:wavezly/screens/purchase_book_screen.dart';
import 'package:wavezly/screens/reports_page.dart';
import 'package:wavezly/screens/sales_book_screen.dart';
import 'package:wavezly/screens/sales_screen.dart';
import 'package:wavezly/screens/select_product_buying_screen.dart';
import 'package:wavezly/screens/settings_page.dart';
import 'package:wavezly/screens/stock_book_screen_v2.dart';
import 'package:wavezly/screens/subscription_screen.dart';
import 'package:wavezly/screens/user_list_screen_v1.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/app_permission.dart';
import 'package:wavezly/services/dashboard_service.dart';
import 'package:wavezly/services/permission_service.dart';
import 'package:wavezly/services/local_notification_cache_service.dart';
import 'package:wavezly/sync/connectivity_service.dart';
import 'package:wavezly/sync/sync_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/utils/support_launcher.dart';
import 'package:wavezly/widgets/gradient_app_bar.dart';
import 'package:wavezly/widgets/permission_gate.dart';
import 'package:wavezly/screens/warranty/warranty_list_screen.dart';
import 'package:wavezly/screens/marketing/marketing_screen.dart';

// ============================================================================
// Stitch Design Colors - #26A69A primary, Yellow offer banner
// ============================================================================

class HomeDashboardScreen extends StatefulWidget {
  final Function(int)? onNavTap;
  final int? refreshToken;
  final DashboardSummary? initialSummary;
  final String? initialShopName;

  const HomeDashboardScreen({
    Key? key,
    this.onNavTap,
    this.refreshToken,
    this.initialSummary,
    this.initialShopName,
  }) : super(key: key);

  @override
  State<HomeDashboardScreen> createState() => _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends State<HomeDashboardScreen> {
  final DashboardService _dashboardService = DashboardService();
  final SyncService _syncService = SyncService();
  DashboardSummary? _summary;
  bool _isLoading = false; // Start with false - we use local-first approach
  bool _isBackingUp = false;
  bool _isDayView = true;
  String? _shopName;
  int _badgeRefreshToken = 0; // Token to trigger badge refresh
  StreamSubscription<void>? _dashboardRefreshSub;
  bool _isRefreshingFromServer = false;

  void _onAccessChanged() {
    if (mounted) setState(() {});
  }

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
            'এই ফিচারে আপনার অনুমতি নেই',
            style: GoogleFonts.anekBangla(color: Colors.white),
          ),
        ),
      );
  }

  @override
  void initState() {
    super.initState();
    PermissionService.instance.accessNotifier.addListener(_onAccessChanged);

    // Sync pulls and realtime changes update local data: recompute the
    // figures from local SQLite (no new sync, so this cannot loop).
    _dashboardRefreshSub =
        _syncService.onDashboardRefresh.listen((_) => _reloadLocalSummary());

    // Initialize shop name from initial value or preloaded summary
    _shopName = widget.initialShopName ?? widget.initialSummary?.shopName;

    // Priority 1: If preloaded summary exists, use it immediately
    if (widget.initialSummary != null) {
      _summary = widget.initialSummary;
      // Background refresh to get latest data (silent)
      _loadDashboardData(silent: true);
    } else {
      // Priority 2: Try to load from persistent cache for instant render
      _loadFromCacheThenRefresh();
    }
  }

  /// Load from persistent cache first (instant), then refresh from DB/remote.
  /// Always silent - no loading indicator on first paint (local-first approach).
  Future<void> _loadFromCacheThenRefresh() async {
    try {
      // Try persistent cache first
      final cachedSummary = await _dashboardService.getCachedSummary();
      if (cachedSummary != null && mounted) {
        setState(() {
          _summary = cachedSummary;
          if (cachedSummary.shopName != null) {
            _shopName = cachedSummary.shopName;
          }
        });
      }
      // Always do background refresh (silent) - getSummary is offline-first anyway
      _loadDashboardData(silent: true);
    } catch (e) {
      print('Cache load error: $e');
      // Fallback: still do silent load since service is offline-first
      _loadDashboardData(silent: true);
    }
  }

  @override
  void didUpdateWidget(HomeDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reload dashboard data when refresh token changes (silent refresh, no loader)
    if (widget.refreshToken != oldWidget.refreshToken) {
      _loadDashboardData(silent: true);
    }
  }

  @override
  void dispose() {
    PermissionService.instance.accessNotifier
        .removeListener(_onAccessChanged);
    _dashboardRefreshSub?.cancel();
    super.dispose();
  }

  void _applySummary(DashboardSummary summary) {
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _isLoading = false;
      if (summary.shopName != null) {
        _shopName = summary.shopName;
      }
    });
  }

  /// Recompute from local SQLite only.
  Future<void> _reloadLocalSummary() async {
    try {
      _applySummary(await _dashboardService.getSummary());
    } catch (e) {
      print('Dashboard local reload error: $e');
    }
  }

  /// Pull from the server, then show the refreshed figures.
  Future<void> _refreshFromServer() async {
    if (_isRefreshingFromServer) return;
    _isRefreshingFromServer = true;
    try {
      _applySummary(await _dashboardService.refreshFromServer());
    } catch (e) {
      print('Dashboard server refresh error: $e');
    } finally {
      _isRefreshingFromServer = false;
    }
  }

  Future<void> _loadDashboardData({bool silent = false}) async {
    if (!silent) {
      setState(() => _isLoading = true);
    }

    try {
      // Local figures first (instant), then the server refresh updates the UI.
      _applySummary(await _dashboardService.getSummary());
    } catch (e) {
      print('Dashboard load error: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }

    unawaited(_refreshFromServer());
  }

  // Keeps home snackbars above the bottom nav bar.
  static const EdgeInsets _snackBarMargin = EdgeInsets.fromLTRB(16, 0, 16, 16);

  void _showComingSoon(String label) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: _snackBarMargin,
          backgroundColor: ColorPalette.nileBlue,
          duration: const Duration(seconds: 2),
          content: Text(
            '$label শীঘ্রই আসছে',
            style: GoogleFonts.anekBangla(color: Colors.white),
          ),
        ),
      );
  }

  void _showBackupMessage(
    String message, {
    bool isError = false,
    bool withRetry = false,
  }) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: _snackBarMargin,
          backgroundColor:
              isError ? ColorPalette.red500 : ColorPalette.nileBlue,
          duration: Duration(seconds: withRetry ? 6 : 3),
          // Auto-dismiss even with the retry action (it would otherwise stay).
          persist: false,
          content: Text(
            message,
            style: GoogleFonts.anekBangla(color: Colors.white),
          ),
          action: withRetry
              ? SnackBarAction(
                  label: 'আবার চেষ্টা করুন',
                  textColor: Colors.white,
                  onPressed: _handleDataBackup,
                )
              : null,
        ),
      );
  }

  String _formatBengaliNumber(double number) {
    final bengaliDigits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
    final intValue = number.abs().toInt();
    final formatted = intValue.toString().split('').map((d) {
      final digit = int.tryParse(d);
      return digit != null ? bengaliDigits[digit] : d;
    }).join('');
    return number < 0 ? '-$formatted' : formatted;
  }

  Future<void> _openPurchase() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => const PermissionGate(
              permission: AppPermission.purchase,
              child: SelectProductBuyingScreen())),
    );
    if (mounted) _reloadLocalSummary();
  }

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
    if (mounted) _reloadLocalSummary();
  }

  Future<void> _launchWhatsApp() async {
    await SupportLauncher.openSupportChat(context);
  }

  String? _formatBackupTimestamp(String? rawTimestamp) {
    if (rawTimestamp == null || rawTimestamp.isEmpty) {
      return null;
    }

    final parsed = DateTime.tryParse(rawTimestamp)?.toLocal();
    if (parsed == null) {
      return null;
    }

    final formatted = DateFormat('dd MMM, hh:mm a').format(parsed);
    return 'শেষ ব্যাকআপ: ${NumberFormatter.englishToBengali(formatted)}';
  }

  Future<void> _handleDataBackup() async {
    if (_isBackingUp) return;
    setState(() => _isBackingUp = true);

    try {
      // Real reachability check: an interface being up is not enough.
      if (!await ConnectivityService().hasInternet()) {
        _showBackupMessage(
          'ইন্টারনেট সংযোগ নেই। সংযোগ চালু করে আবার চেষ্টা করুন।',
          isError: true,
          withRetry: true,
        );
        return;
      }

      final status = await _syncService.getSyncStatus();
      if (status['is_syncing'] as bool? ?? false) {
        _showBackupMessage(
          'ডাটা সিঙ্ক চলছে। একটু পরে আবার চেষ্টা করুন।',
          withRetry: true,
        );
        return;
      }

      final result = await _syncService
          .backupAllData()
          .timeout(const Duration(seconds: 30));

      if (!result.success) {
        final String message;
        if (result.error == 'Device is offline') {
          message = 'ইন্টারনেট সংযোগ নেই। সংযোগ চালু করে আবার চেষ্টা করুন।';
        } else if (result.error == 'Sync already in progress') {
          message = 'ডাটা সিঙ্ক চলছে। একটু পরে আবার চেষ্টা করুন।';
        } else if (result.failedCount > 0) {
          message = 'ব্যাকআপ অসম্পূর্ণ: '
              '${NumberFormatter.englishToBengali(result.failedCount.toString())}'
              'টি রেকর্ড আপলোড হয়নি।';
        } else {
          message = 'ডাটা ব্যাকআপ সম্পন্ন করা যায়নি।';
        }
        print('Backup failed: ${result.error}');
        _showBackupMessage(message, isError: true, withRetry: true);
        return;
      }

      await _dashboardService.saveLastBackupTime(DateTime.now());
      await _reloadLocalSummary();

      final count =
          NumberFormatter.englishToBengali(result.syncedCount.toString());
      _showBackupMessage(
        result.syncedCount > 0
            ? 'ডাটা ব্যাকআপ সম্পন্ন হয়েছে। $countটি রেকর্ড সিঙ্ক হয়েছে।'
            : 'ডাটা ব্যাকআপ সম্পন্ন হয়েছে। নতুন কোনো পরিবর্তন ছিল না।',
      );
    } on TimeoutException {
      _showBackupMessage(
        'ব্যাকআপে বেশি সময় লাগছে। ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।',
        isError: true,
        withRetry: true,
      );
    } catch (e) {
      print('Backup error: $e');
      _showBackupMessage(
        'ডাটা ব্যাকআপ সম্পন্ন করা যায়নি।',
        isError: true,
        withRetry: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isBackingUp = false);
      }
    }
  }

  Widget _buildBackupButton() {
    final label = _isBackingUp ? 'ব্যাকআপ হচ্ছে...' : 'ডাটা ব্যাকআপ';

    return Material(
      color: Colors.black.withOpacity(0.06),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: _isBackingUp ? null : _handleDataBackup,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isBackingUp)
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.black87),
                  ),
                )
              else
                const Icon(
                  Icons.cloud_upload_outlined,
                  size: 12,
                  color: Colors.black87,
                ),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.anekBangla(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppBarTitle() {
    final backupLabel = _formatBackupTimestamp(_summary?.lastBackupTime);

    return Column(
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
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _buildBackupButton(),
            if (backupLabel != null)
              Text(
                backupLabel,
                style: GoogleFonts.anekBangla(
                  fontSize: 10,
                  fontWeight: FontWeight.w400,
                  color: Colors.black54,
                ),
              ),
          ],
        ),
      ],
    );
  }

  Stream<int> _getUnreadCountStream() {
    final cacheService = LocalNotificationCacheService();
    return Stream.periodic(const Duration(seconds: 30), (_) async {
      try {
        return await cacheService.getUnreadCount();
      } catch (e) {
        return 0;
      }
    }).asyncMap((future) => future);
  }

  List<Widget> _buildAppBarActions() {
    return [
      // Chat icon (WhatsApp style)
      IconButton(
        icon: const Icon(Icons.chat, color: Colors.black87),
        onPressed: _launchWhatsApp,
      ),
      // Notifications with unread count badge
      StreamBuilder<int>(
        key: ValueKey(_badgeRefreshToken), // Force rebuild when token changes
        stream: _getUnreadCountStream(),
        initialData: 0,
        builder: (context, snapshot) {
          final unreadCount = snapshot.data ?? 0;

          return Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications, color: Colors.black87),
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const NotificationsScreen()),
                  );
                  // Refresh badge count after returning
                  if (mounted) {
                    setState(() {
                      _badgeRefreshToken++; // Trigger badge refresh
                    });
                  }
                },
              ),
              if (unreadCount > 0)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    constraints:
                        const BoxConstraints(minWidth: 16, minHeight: 16),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      unreadCount > 9 ? '9+' : unreadCount.toString(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      // Settings icon (hidden for staff without the settings permission)
      if (PermissionService.instance.can(AppPermission.settings))
        IconButton(
          icon: const Icon(Icons.settings, color: Colors.black87),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => PermissionGate(
                    permission: AppPermission.settings,
                    child: SettingsPage())),
          ),
        ),
      const SizedBox(width: 8), // Right padding
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorPalette.gray100, // Stitch: #F3F4F6
      appBar: GradientAppBar(
        title: _buildAppBarTitle(),
        actions: _buildAppBarActions(),
      ),
      body: RefreshIndicator(
        color: ColorPalette.tealAccent,
        onRefresh: _refreshFromServer,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // Summary card (no overlap)
                _SummaryCard(
                  summary: _summary,
                  isLoading: _isLoading,
                  isDayView: _isDayView,
                  onToggleView: (isDay) {
                    setState(() => _isDayView = isDay);
                  },
                  formatNumber: _formatBengaliNumber,
                ),
                const SizedBox(height: 16),
                // Big buy / sell entry points
                Row(
                  children: [
                    Expanded(
                      child: _BigActionCard(
                        icon: Icons.add_shopping_cart,
                        label: AppStrings.of(context).buyTitle,
                        subtitle: 'মাল কিনুন',
                        color: ColorPalette.navOrange,
                        bgColor: ColorPalette.orange100,
                        locked: !PermissionService.instance
                            .can(AppPermission.purchase),
                        onTap: _openPurchase,
                        onLockedTap: _showNoPermission,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _BigActionCard(
                        icon: Icons.sell,
                        label: 'বেচা',
                        subtitle: 'বিক্রি করুন',
                        color: ColorPalette.navBlue,
                        bgColor: ColorPalette.blue100,
                        locked:
                            !PermissionService.instance.can(AppPermission.sell),
                        onTap: _openSell,
                        onLockedTap: _showNoPermission,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Yellow Offer banner (Stitch design)
                _OfferBanner(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const SubscriptionScreen()),
                  ),
                ),
                const SizedBox(height: 16),
                // Section: খাতা সমূহ
                _SectionCard(
                  title: 'খাতা সমূহ',
                  items: [
                    _GridItemData(
                      icon: Icons.menu_book,
                      label: AppStrings.of(context).purchaseBookTitle,
                      permission: AppPermission.purchase,
                      bgColor: ColorPalette.orange100,
                      iconColor: ColorPalette.orange600,
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const PurchaseBookScreen())),
                    ),
                    _GridItemData(
                      icon: Icons.receipt_long,
                      label: AppStrings.of(context).salesBookTitle,
                      permission: AppPermission.sell,
                      bgColor: ColorPalette.blue100,
                      iconColor: ColorPalette.blue600,
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const SalesBookScreen())),
                    ),
                    _GridItemData(
                      icon: Icons.pending_actions,
                      label: 'বাকির খাতা',
                      permission: AppPermission.dueBook,
                      bgColor: ColorPalette.red100,
                      iconColor: ColorPalette.red600,
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const CustomersPage())),
                    ),
                    _GridItemData(
                      icon: Icons.payments,
                      label: 'খরচের খাতা',
                      permission: AppPermission.expense,
                      bgColor: ColorPalette.teal100,
                      iconColor: ColorPalette.teal600,
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) =>
                                  const ExpenseManagementScreenV3())),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Section: আপনার ব্যবসার জন্য
                _SectionCard(
                  title: 'আপনার ব্যবসার জন্য',
                  items: [
                    _GridItemData(
                      icon: Icons.groups,
                      label: 'যোগাযোগ',
                      bgColor: ColorPalette.indigo100,
                      iconColor: ColorPalette.indigo600,
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const ContactsScreen())),
                    ),
                    _GridItemData(
                      icon: Icons.inventory_2,
                      label: AppStrings.of(context).productListTitle,
                      permission: AppPermission.stock,
                      bgColor: ColorPalette.amber100,
                      iconColor: ColorPalette.amber600,
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const ProductListScreen())),
                    ),
                    _GridItemData(
                      icon: Icons.warehouse,
                      label: 'স্টকের হিসাব',
                      permission: AppPermission.stock,
                      bgColor: ColorPalette.lime100,
                      iconColor: ColorPalette.lime600,
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const StockBookScreenV2())),
                    ),
                    _GridItemData(
                      icon: Icons.analytics,
                      label: 'ব্যবসার রিপোর্ট',
                      permission: AppPermission.reports,
                      bgColor: ColorPalette.sky100,
                      iconColor: ColorPalette.sky600,
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const ReportsPage())),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Section: অন্যান্য (8 items)
                _SectionCard(
                  title: 'অন্যান্য',
                  crossAxisCount: 4,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 24,
                  items: [
                    _GridItemData(
                      icon: Icons.point_of_sale,
                      label: 'ক্যাশবক্স',
                      permission: AppPermission.cashbox,
                      bgColor: ColorPalette.emerald50,
                      iconColor: ColorPalette.emerald600,
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const CashboxScreenV2())),
                    ),
                    _GridItemData(
                      icon: Icons.admin_panel_settings,
                      label: 'অ্যাপ অ্যাক্সেস',
                      ownerOnly: true,
                      bgColor: ColorPalette.purple100,
                      iconColor: ColorPalette.purple600,
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const UserListScreenV1())),
                    ),
                    _GridItemData(
                      icon: Icons.campaign,
                      label: 'মার্কেটিং',
                      bgColor: ColorPalette.rose100,
                      iconColor: ColorPalette.rose600,
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const MarketingScreen())),
                    ),
                    _GridItemData(
                      icon: Icons.smartphone,
                      label: 'টপ আপ',
                      bgColor: ColorPalette.violet100,
                      iconColor: ColorPalette.violet600,
                      onTap: () => _showComingSoon('টপ আপ'),
                    ),
                    _GridItemData(
                      icon: Icons.verified,
                      label: 'ওয়ারেন্টি',
                      bgColor: ColorPalette.fuchsia100,
                      iconColor: ColorPalette.fuchsia600,
                      permission: AppPermission.sell,
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const WarrantyListScreen())),
                    ),
                    _GridItemData(
                      icon: Icons.event_busy,
                      label: 'মেয়াদোত্তীর্ণ',
                      permission: AppPermission.stock,
                      bgColor: ColorPalette.red100,
                      iconColor: ColorPalette.red600,
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const ExpiryHandlingScreen())),
                    ),
                    _GridItemData(
                      icon: Icons.print,
                      label: 'প্রিন্টার',
                      bgColor: ColorPalette.cyan100,
                      iconColor: ColorPalette.cyan600,
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const PrinterScreen())),
                    ),
                    _GridItemData(
                      icon: Icons.account_balance_wallet,
                      label: 'পুঁজি',
                      bgColor: ColorPalette.yellow100,
                      iconColor: ColorPalette.yellow600,
                      onTap: () => _showComingSoon('পুঁজি'),
                    ),
                    _GridItemData(
                      icon: Icons.delete_outline_rounded,
                      label: 'রিসাইকেল বিন',
                      bgColor: ColorPalette.gray100,
                      iconColor: ColorPalette.gray600,
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const RecycleBinScreen())),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Support card
                _SupportCard(onLiveChatTap: _launchWhatsApp),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// SUMMARY CARD WIDGET
// ============================================================================

class _SummaryCard extends StatelessWidget {
  final DashboardSummary? summary;
  final bool isLoading;
  final bool isDayView;
  final Function(bool) onToggleView;
  final String Function(double) formatNumber;

  const _SummaryCard({
    this.summary,
    required this.isLoading,
    required this.isDayView,
    required this.onToggleView,
    required this.formatNumber,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColorPalette.gray100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            offset: const Offset(0, 4),
            blurRadius: 6,
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Row 1: Balance, Today's Sales, Toggle
          IntrinsicHeight(
            child: Row(
              children: [
                // Balance
                Expanded(
                  child: _SummaryItem(
                    label: 'ব্যালেন্স',
                    value: isLoading
                        ? '...'
                        : '${formatNumber(summary?.balance ?? 0)} ৳',
                    valueColor: ColorPalette.red500,
                    isLarge: true,
                  ),
                ),
                _VerticalDivider(),
                // Today's Sales
                Expanded(
                  child: _SummaryItem(
                    label: isDayView ? 'আজকের বিক্রি' : 'এই মাসের বিক্রি',
                    value: isLoading
                        ? '...'
                        : '${formatNumber(isDayView ? (summary?.todaySales ?? 0) : (summary?.monthSales ?? 0))} ৳',
                    valueColor: ColorPalette.tealAccent,
                    isLarge: true,
                  ),
                ),
                _VerticalDivider(),
                // Toggle
                Expanded(
                  child: Center(
                    child: _SegmentedToggle(
                      isDayView: isDayView,
                      onToggle: onToggleView,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: ColorPalette.gray100),
          const SizedBox(height: 16),
          // Row 2: Expenses, Dues, Stock
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _SummaryItem(
                    label: isDayView ? 'আজকের ব্যয়' : 'এই মাসের ব্যয়',
                    value: isLoading
                        ? '...'
                        : '${formatNumber(isDayView ? (summary?.todayExpenses ?? 0) : (summary?.monthExpenses ?? 0))} ৳',
                    valueColor: ColorPalette.red500,
                  ),
                ),
                _VerticalDivider(),
                Expanded(
                  child: _SummaryItem(
                    label: AppStrings.of(context).dueToReceive,
                    value: isLoading
                        ? '...'
                        : '${formatNumber(summary?.duesGiven ?? 0)} ৳',
                    valueColor: ColorPalette.red500,
                  ),
                ),
                _VerticalDivider(),
                Expanded(
                  child: _SummaryItem(
                    label: 'স্টক সংখ্যা',
                    value: isLoading
                        ? '...'
                        : formatNumber((summary?.stockCount ?? 0).toDouble()),
                    valueColor: ColorPalette.green500,
                    isLarge: true,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  final bool isLarge;

  const _SummaryItem({
    required this.label,
    required this.value,
    required this.valueColor,
    this.isLarge = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          label,
          style: GoogleFonts.anekBangla(
            fontSize: 12,
            color: ColorPalette.slate500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.anekBangla(
            fontSize: isLarge ? 18 : 15,
            fontWeight: FontWeight.bold,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

class _VerticalDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      color: ColorPalette.gray100,
      margin: EdgeInsets.zero,
    );
  }
}

class _SegmentedToggle extends StatelessWidget {
  final bool isDayView;
  final Function(bool) onToggle;

  const _SegmentedToggle({
    required this.isDayView,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ColorPalette.gray100,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ToggleButton(
            label: 'দিন',
            isActive: isDayView,
            onTap: () => onToggle(true),
          ),
          _ToggleButton(
            label: 'মাস',
            isActive: !isDayView,
            onTap: () => onToggle(false),
          ),
        ],
      ),
    );
  }
}

class _ToggleButton extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _ToggleButton({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isActive ? ColorPalette.tealAccent : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    offset: const Offset(0, 1),
                    blurRadius: 2,
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: GoogleFonts.anekBangla(
            fontSize: 14,
            fontWeight: isActive ? FontWeight.w500 : FontWeight.normal,
            color: isActive ? Colors.white : ColorPalette.slate500,
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// OFFER BANNER WIDGET - YELLOW GRADIENT (Stitch Design)
// ============================================================================

class _OfferBanner extends StatelessWidget {
  final VoidCallback? onTap;

  const _OfferBanner({this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: const LinearGradient(
            colors: [
              ColorPalette.offerYellowStart, // #FBBF24
              ColorPalette.offerYellowEnd, // #F59E0B
            ],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              offset: const Offset(0, 4),
              blurRadius: 8,
            ),
          ],
        ),
        child: Stack(
          children: [
            // Decorative celebration icon watermark
            Positioned(
              top: 0,
              right: 0,
              child: Opacity(
                opacity: 0.2,
                child: Icon(
                  Icons.celebration,
                  size: 64,
                  color: Colors.white,
                ),
              ),
            ),
            // Content
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'OFFER',
                                style: GoogleFonts.anekBangla(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'নতুন বছর উপলক্ষে',
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                                style: GoogleFonts.anekBangla(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '২০২৫৳',
                              style: GoogleFonts.anekBangla(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'ছাড়ে লাইফটাইম প্যাক',
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                                style: GoogleFonts.anekBangla(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Opacity(
                          opacity: 0.8,
                          child: Text(
                            'সাথে থাকছে নিশ্চিত উপহার',
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                            style: GoogleFonts.anekBangla(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // CTA Button - White
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.15),
                          offset: const Offset(0, 2),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                    child: Text(
                      'ট্যাপ করুন',
                      style: GoogleFonts.anekBangla(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// SECTION CARD WIDGET
// ============================================================================

class _GridItemData {
  final IconData icon;
  final String label;
  final Color bgColor;
  final Color iconColor;
  final VoidCallback? onTap;

  /// Marks a feature that is not available yet: the tile is dimmed,
  /// shows a small clock badge and ignores taps.
  final bool comingSoon;

  /// Staff need this permission to see the tile (owners always do).
  final AppPermission? permission;

  /// Only the owner sees the tile.
  final bool ownerOnly;

  _GridItemData({
    required this.icon,
    required this.label,
    required this.bgColor,
    required this.iconColor,
    this.onTap,
    this.comingSoon = false,
    this.permission,
    this.ownerOnly = false,
  });

  bool get isAllowed =>
      PermissionGate.allows(permission: permission, ownerOnly: ownerOnly);
}

class _SectionCard extends StatelessWidget {
  final String title;
  final List<_GridItemData> items;
  final int crossAxisCount;
  final double mainAxisSpacing;
  final double crossAxisSpacing;

  const _SectionCard({
    required this.title,
    required this.items,
    this.crossAxisCount = 4,
    this.mainAxisSpacing = 16.0,
    this.crossAxisSpacing = 16.0,
  });

  @override
  Widget build(BuildContext context) {
    final items = this.items.where((item) => item.isAllowed).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColorPalette.gray100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            offset: const Offset(0, 4),
            blurRadius: 6,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: ColorPalette.gray50,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
              border: Border(
                bottom: BorderSide(color: ColorPalette.gray100),
              ),
            ),
            child: Text(
              title,
              style: GoogleFonts.anekBangla(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: ColorPalette.gray700,
              ),
            ),
          ),
          // Grid
          Padding(
            padding: const EdgeInsets.all(16),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: crossAxisSpacing,
                mainAxisSpacing: mainAxisSpacing,
                childAspectRatio: 0.85,
              ),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return _GridItem(
                  icon: item.icon,
                  label: item.label,
                  bgColor: item.bgColor,
                  iconColor: item.iconColor,
                  onTap: item.onTap,
                  comingSoon: item.comingSoon,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _GridItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color bgColor;
  final Color iconColor;
  final VoidCallback? onTap;
  final bool comingSoon;

  const _GridItem({
    required this.icon,
    required this.label,
    required this.bgColor,
    required this.iconColor,
    this.onTap,
    this.comingSoon = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      // A coming-soon tile never navigates, even if an onTap is supplied.
      onTap: comingSoon ? null : onTap,
      borderRadius: BorderRadius.circular(8),
      child: Opacity(
        opacity: comingSoon ? 0.5 : 1.0,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 40,
              height: 40,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: bgColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: iconColor, size: 20),
                  ),
                  if (comingSoon)
                    Positioned(
                      top: -4,
                      right: -4,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: ColorPalette.gray100),
                        ),
                        child: const Icon(
                          Icons.schedule,
                          size: 10,
                          color: ColorPalette.gray500,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.anekBangla(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: ColorPalette.gray600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// SUPPORT CARD WIDGET
// ============================================================================

class _SupportCard extends StatelessWidget {
  final VoidCallback? onLiveChatTap;

  const _SupportCard({this.onLiveChatTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColorPalette.gray100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            offset: const Offset(0, 4),
            blurRadius: 6,
          ),
        ],
      ),
      child: Row(
        children: [
          // Icon
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: Color(0xFFD1FAE5), // emerald-100
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.support_agent,
              color: ColorPalette.emerald600,
              size: 26,
            ),
          ),
          const SizedBox(width: 16),
          // Text
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'যেকোনো প্রয়োজনে',
                  style: GoogleFonts.anekBangla(
                    fontSize: 12,
                    color: ColorPalette.slate500,
                  ),
                ),
                Text(
                  'এক্সপার্টের কাছ থেকে সহায়তা নিন',
                  style: GoogleFonts.anekBangla(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: ColorPalette.gray800,
                  ),
                ),
              ],
            ),
          ),
          // Button
          ElevatedButton(
            onPressed: onLiveChatTap,
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  ColorPalette.navBlue, // Blue to match reference design
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              elevation: 1,
            ),
            child: Text(
              'লাইভ চ্যাট',
              style: GoogleFonts.anekBangla(
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// BIG BUY / SELL CARD
// ============================================================================

class _BigActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final Color bgColor;
  final bool locked;
  final VoidCallback onTap;
  final VoidCallback onLockedTap;

  const _BigActionCard({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.bgColor,
    required this.locked,
    required this.onTap,
    required this.onLockedTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = locked ? ColorPalette.gray400 : color;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: locked ? onLockedTap : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ColorPalette.gray200),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: locked ? ColorPalette.gray100 : bgColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(locked ? Icons.lock_outline : icon,
                    color: fg, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: GoogleFonts.anekBangla(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: locked ? ColorPalette.gray400 : ColorPalette.gray900,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: GoogleFonts.anekBangla(
                        fontSize: 12,
                        color: ColorPalette.gray500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
