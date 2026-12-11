import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wavezly/config/database_config.dart';
import 'package:wavezly/services/app_lock_service.dart';
import 'package:wavezly/services/notification_service.dart';
import 'package:wavezly/services/popup_policy.dart';
import 'package:wavezly/services/promo_service.dart';
import 'package:wavezly/widgets/popups/notification_permission_sheet.dart';
import 'package:wavezly/widgets/popups/promo_dialog.dart';
import 'package:wavezly/widgets/popups/rating_sheet.dart';

/// The popup picked for this launch (and the promo row when it is a promo).
class PopupDecision {
  const PopupDecision(this.kind, {this.promo});

  final PopupKind kind;
  final AppPromo? promo;
}

/// Shows at most one launch popup per app launch, after Home has loaded:
/// notification permission, then promo, then rating ([PopupPolicy]).
///
/// All "seen" state lives in SharedPreferences under the `popup_` prefix.
class PopupCoordinator {
  PopupCoordinator({
    DateTime Function()? now,
    Future<bool> Function()? needsNotificationPermission,
    Future<AppPromo?> Function()? fetchPromo,
    Future<int> Function()? countSales,
    bool Function()? isBlocked,
  })  : _now = now ?? DateTime.now,
        _needsNotificationPermission =
            needsNotificationPermission ?? NotificationService.needsPermission,
        _fetchPromo = fetchPromo ?? PromoService().fetchNewestActivePromo,
        _countSales = countSales ?? _countLocalSales,
        _isBlocked = isBlocked ?? (() => AppLockService.instance.isLockShowing);

  static final PopupCoordinator instance = PopupCoordinator();

  static const String keyPrefix = 'popup_';
  static const String _installedAtKey = 'popup_installed_at';
  static const String _notifAskCountKey = 'popup_notif_ask_count';
  static const String _notifLastAskedAtKey = 'popup_notif_last_asked_at';
  static const String _notifAcceptedKey = 'popup_notif_accepted';
  static const String _seenPromoIdsKey = 'popup_seen_promo_ids';
  static const String _ratingLastShownAtKey = 'popup_rating_last_shown_at';
  static const String _ratingCloseCountKey = 'popup_rating_close_count';
  static const String _ratedKey = 'popup_rated';

  /// Debug builds only: replaces the sales count, so the rating sheet can be
  /// tested on an account with few sales.
  static const String _debugSalesOverrideKey = 'popup_debug_sales_override';

  final DateTime Function() _now;
  final Future<bool> Function() _needsNotificationPermission;
  final Future<AppPromo?> Function() _fetchPromo;
  final Future<int> Function() _countSales;
  final bool Function() _isBlocked;

  bool _ranThisLaunch = false;
  bool _waiting = false;

  /// True once this launch has had its chance at a popup.
  bool get ranThisLaunch => _ranThisLaunch;

  static Future<int> _countLocalSales() async {
    try {
      final rows = await DatabaseConfig.database.rawQuery(
        'SELECT COUNT(*) AS n FROM sales WHERE deleted_at IS NULL',
      );
      return (rows.first['n'] as int?) ?? 0;
    } catch (e) {
      debugPrint('PopupCoordinator: sales count failed: $e');
      return 0;
    }
  }

  // --- State ------------------------------------------------------------------

  static DateTime? _readTime(SharedPreferences p, String key) {
    final ms = p.getInt(key);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<PopupState> loadState() async {
    final p = await SharedPreferences.getInstance();
    return PopupState(
      installedAt: _readTime(p, _installedAtKey),
      notifAskCount: p.getInt(_notifAskCountKey) ?? 0,
      notifLastAskedAt: _readTime(p, _notifLastAskedAtKey),
      notifAccepted: p.getBool(_notifAcceptedKey) ?? false,
      seenPromoIds: (p.getStringList(_seenPromoIdsKey) ?? const []).toSet(),
      ratingLastShownAt: _readTime(p, _ratingLastShownAtKey),
      ratingCloseCount: p.getInt(_ratingCloseCountKey) ?? 0,
      rated: p.getBool(_ratedKey) ?? false,
    );
  }

  Future<void> saveState(PopupState s) async {
    final p = await SharedPreferences.getInstance();
    Future<void> time(String key, DateTime? t) =>
        t == null ? p.remove(key) : p.setInt(key, t.millisecondsSinceEpoch);
    await time(_installedAtKey, s.installedAt);
    await p.setInt(_notifAskCountKey, s.notifAskCount);
    await time(_notifLastAskedAtKey, s.notifLastAskedAt);
    await p.setBool(_notifAcceptedKey, s.notifAccepted);
    await p.setStringList(_seenPromoIdsKey, s.seenPromoIds.toList());
    await time(_ratingLastShownAtKey, s.ratingLastShownAt);
    await p.setInt(_ratingCloseCountKey, s.ratingCloseCount);
    await p.setBool(_ratedKey, s.rated);
  }

  Future<void> _update(PopupState Function(PopupState) change) async {
    await saveState(change(await loadState()));
  }

  // --- Decision -----------------------------------------------------------------

  /// Picks this launch's popup. Only the first call per launch can return
  /// one; later calls return null. Inputs are gathered lazily in priority
  /// order, so a notification launch makes no network call.
  Future<PopupDecision?> decideForLaunch() async {
    if (_ranThisLaunch) return null;
    _ranThisLaunch = true;

    final now = _now();
    var state = await loadState();
    if (state.installedAt == null) {
      state = state.copyWith(installedAt: now);
      await saveState(state);
    }

    final needsNotif = await _needsNotificationPermission();
    if (PopupPolicy.shouldAskNotification(
      state,
      _inputs(needsNotif: needsNotif),
      now,
    )) {
      return const PopupDecision(PopupKind.notificationPermission);
    }

    final promo = await _fetchPromo();
    if (PopupPolicy.shouldShowPromo(
      state,
      _inputs(needsNotif: needsNotif, promoId: promo?.id),
    )) {
      return PopupDecision(PopupKind.promo, promo: promo);
    }

    final sales = await _salesCount();
    if (PopupPolicy.shouldShowRating(
      state,
      _inputs(needsNotif: needsNotif, promoId: promo?.id, sales: sales),
      now,
    )) {
      return const PopupDecision(PopupKind.rating);
    }
    return null;
  }

  static PopupInputs _inputs({
    required bool needsNotif,
    String? promoId,
    int sales = 0,
  }) =>
      PopupInputs(
        needsNotificationPermission: needsNotif,
        newestPromoId: promoId,
        salesCount: sales,
      );

  Future<int> _salesCount() async {
    if (kDebugMode) {
      final p = await SharedPreferences.getInstance();
      final override = p.getInt(_debugSalesOverrideKey);
      if (override != null) return override;
    }
    return _countSales();
  }

  // --- Recording ----------------------------------------------------------------

  Future<void> recordNotificationAsked({required bool accepted}) => _update(
        (s) =>
            PopupPolicy.recordNotificationAsked(s, _now(), accepted: accepted),
      );

  Future<void> recordNotificationAccepted() =>
      _update((s) => s.copyWith(notifAccepted: true));

  Future<void> recordPromoSeen(String promoId) =>
      _update((s) => PopupPolicy.recordPromoSeen(s, promoId));

  Future<void> recordRatingShown() =>
      _update((s) => PopupPolicy.recordRatingShown(s, _now()));

  Future<void> recordRated() => _update(PopupPolicy.recordRated);

  Future<void> recordRatingClosed() => _update(PopupPolicy.recordRatingClosed);

  // --- Showing ------------------------------------------------------------------

  /// Called by Home once its first figures are on screen. Waits for the app
  /// lock and for Home to be the top route, then shows at most one popup.
  Future<void> maybeShow(BuildContext context) async {
    if (_ranThisLaunch || _waiting) return;
    _waiting = true;
    final ready = await _waitUntilReady(context);
    _waiting = false;
    if (!ready || !context.mounted) return;

    final decision = await decideForLaunch();
    if (decision == null || !context.mounted) return;
    if (!await _waitUntilReady(context) || !context.mounted) return;

    switch (decision.kind) {
      case PopupKind.notificationPermission:
        await recordNotificationAsked(accepted: false);
        if (!context.mounted) return;
        final accepted = await NotificationPermissionSheet.show(context);
        if (accepted) {
          await recordNotificationAccepted();
          await NotificationService.requestPermission();
        }
      case PopupKind.promo:
        final promo = decision.promo!;
        await recordPromoSeen(promo.id);
        if (!context.mounted) return;
        await PromoDialog.show(context, promo);
      case PopupKind.rating:
        await recordRatingShown();
        if (!context.mounted) return;
        final rated = await RatingSheet.show(context, onRated: recordRated);
        if (!rated) await recordRatingClosed();
    }
  }

  /// Polls until no lock screen is up and [context]'s route is on top.
  /// Gives up after two minutes (the popup waits for the next launch).
  Future<bool> _waitUntilReady(BuildContext context) async {
    // The lock screen is pushed in a post-frame callback; let it appear.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    for (var i = 0; i < 240; i++) {
      if (!context.mounted) return false;
      final isTop = ModalRoute.of(context)?.isCurrent ?? true;
      if (!_isBlocked() && isTop) return true;
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    return false;
  }

  // --- Debug ----------------------------------------------------------------------

  /// Debug menu: forget every popup's state, so the next launch starts over.
  Future<void> resetForDebug() async {
    final p = await SharedPreferences.getInstance();
    for (final key in p.getKeys().where((k) => k.startsWith(keyPrefix))) {
      await p.remove(key);
    }
    _ranThisLaunch = false;
  }

  /// Debug menu: backdate the install to 8 days ago and count 10 sales, so
  /// the rating sheet is due once notification and promo are out of the way.
  Future<void> makeRatingEligibleForDebug() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_debugSalesOverrideKey, PopupPolicy.ratingMinSales);
    await _update(
      (s) => PopupState(
        installedAt: _now().subtract(const Duration(days: 8)),
        notifAskCount: s.notifAskCount,
        notifLastAskedAt: s.notifLastAskedAt,
        notifAccepted: s.notifAccepted,
        seenPromoIds: s.seenPromoIds,
      ),
    );
    _ranThisLaunch = false;
  }
}
