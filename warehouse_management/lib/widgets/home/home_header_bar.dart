import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/models/app_permission.dart';
import 'package:wavezly/screens/notifications_screen.dart';
import 'package:wavezly/screens/settings_page.dart';
import 'package:wavezly/services/dashboard_service.dart';
import 'package:wavezly/services/local_notification_cache_service.dart';
import 'package:wavezly/services/permission_service.dart';
import 'package:wavezly/sync/connectivity_service.dart';
import 'package:wavezly/sync/sync_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/utils/support_launcher.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/widgets/permission_gate.dart';

/// The header shared by the three bottom tabs (অনলাইন শপ, হোম, বাড়তি আয়):
/// [HkHomeHeader] plus the state behind it — shop name, last backup time,
/// the "ডাটা ব্যাকআপ" flow, the unread-notification badge, support and
/// settings.
///
/// Call [HomeHeaderBarState.backup] (through a GlobalKey) to start a backup
/// from elsewhere, e.g. the onboarding card.
class HomeHeaderBar extends StatefulWidget implements PreferredSizeWidget {
  const HomeHeaderBar({
    super.key,
    this.initialShopName,
    this.onBackupCompleted,
  });

  final String? initialShopName;

  /// Called after a successful backup, so screens can refresh.
  final VoidCallback? onBackupCompleted;

  @override
  Size get preferredSize => const Size.fromHeight(HkSize.homeAppBar);

  @override
  State<HomeHeaderBar> createState() => HomeHeaderBarState();
}

class HomeHeaderBarState extends State<HomeHeaderBar> {
  final DashboardService _dashboardService = DashboardService();
  final SyncService _syncService = SyncService();
  final LocalNotificationCacheService _notifications =
      LocalNotificationCacheService();

  String? _shopName;
  String? _lastBackupIso;
  bool _isBackingUp = false;
  int _unread = 0;
  StreamSubscription<void>? _refreshSub;
  Timer? _badgeTimer;

  // Keeps snackbars above the bottom nav bar.
  static const EdgeInsets _snackBarMargin = EdgeInsets.fromLTRB(16, 0, 16, 16);

  @override
  void initState() {
    super.initState();
    _shopName = widget.initialShopName;
    _refreshSub = _syncService.onDashboardRefresh.listen((_) => _reload());
    _reload();
    _refreshBadge();
    _badgeTimer =
        Timer.periodic(const Duration(seconds: 30), (_) => _refreshBadge());
  }

  @override
  void dispose() {
    _refreshSub?.cancel();
    _badgeTimer?.cancel();
    super.dispose();
  }

  Future<void> _reload() async {
    try {
      final cached = await _dashboardService.getCachedSummary();
      final lastBackup = await _dashboardService.getLastBackupTime();
      if (!mounted) return;
      setState(() {
        _shopName = cached?.shopName ?? _shopName;
        _lastBackupIso = lastBackup;
      });
    } catch (e) {
      debugPrint('HomeHeaderBar reload error: $e');
    }
  }

  Future<void> _refreshBadge() async {
    try {
      final count = await _notifications.getUnreadCount();
      if (mounted && count != _unread) setState(() => _unread = count);
    } catch (_) {}
  }

  String _backupTimeLabel() {
    if (_isBackingUp) return 'ব্যাকআপ হচ্ছে...';
    final raw = _lastBackupIso;
    final parsed =
        raw == null || raw.isEmpty ? null : DateTime.tryParse(raw)?.toLocal();
    if (parsed == null) return '—';
    return NumberFormatter.englishToBengali(
        DateFormat('dd MMM, hh:mm a').format(parsed));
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
          content:
              Text(message, style: HkText.body.copyWith(color: Colors.white)),
          action: withRetry
              ? SnackBarAction(
                  label: 'আবার চেষ্টা করুন',
                  textColor: Colors.white,
                  onPressed: backup,
                )
              : null,
        ),
      );
  }

  /// Uploads all local data. Shows the result in a snackbar.
  Future<void> backup() async {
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
        debugPrint('Backup failed: ${result.error}');
        _showBackupMessage(message, isError: true, withRetry: true);
        return;
      }

      await _dashboardService.saveLastBackupTime(DateTime.now());
      await _reload();
      widget.onBackupCompleted?.call();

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
      debugPrint('Backup error: $e');
      _showBackupMessage(
        'ডাটা ব্যাকআপ সম্পন্ন করা যায়নি।',
        isError: true,
        withRetry: true,
      );
    } finally {
      if (mounted) setState(() => _isBackingUp = false);
    }
  }

  Future<void> _openNotifications() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NotificationsScreen()),
    );
    _refreshBadge();
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild when staff permissions change (settings may be locked).
    return ValueListenableBuilder(
      valueListenable: PermissionService.instance.accessNotifier,
      builder: (context, _, __) {
        final canSettings =
            PermissionService.instance.can(AppPermission.settings);
        return HkHomeHeader(
          shopName: _shopName ?? 'হালখাতা ম্যানেজার',
          lastBackup: _backupTimeLabel(),
          onBackup: _isBackingUp ? null : backup,
          onSupport: () => SupportLauncher.openSupportChat(context),
          notificationBadge: _unread,
          onNotifications: _openNotifications,
          onSettings: canSettings
              ? () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PermissionGate(
                        permission: AppPermission.settings,
                        child: SettingsPage(),
                      ),
                    ),
                  )
              : null,
        );
      },
    );
  }
}
