/// Frequency rules for the launch popups (pure logic, no Flutter or I/O).
///
/// [PopupCoordinator] reads a [PopupState] from SharedPreferences, gathers
/// [PopupInputs], asks [PopupPolicy.choose] which popup (if any) to show, and
/// stores the updated state the `record*` methods return.
library;

enum PopupKind { notificationPermission, promo, rating }

/// What has been shown before. Every field is persisted.
class PopupState {
  const PopupState({
    this.installedAt,
    this.notifAskCount = 0,
    this.notifLastAskedAt,
    this.notifAccepted = false,
    this.seenPromoIds = const {},
    this.ratingLastShownAt,
    this.ratingCloseCount = 0,
    this.rated = false,
  });

  /// First launch with the coordinator; the 7-day rating gate counts from it.
  final DateTime? installedAt;

  /// Times the notification explainer has been shown.
  final int notifAskCount;
  final DateTime? notifLastAskedAt;

  /// The user tapped "অনুমতি দিন" (the system dialog took over from there).
  final bool notifAccepted;

  final Set<String> seenPromoIds;

  final DateTime? ratingLastShownAt;

  /// Times the rating sheet was closed with × / back / outside tap.
  final int ratingCloseCount;

  /// The user picked ভালো or খারাপ.
  final bool rated;

  PopupState copyWith({
    DateTime? installedAt,
    int? notifAskCount,
    DateTime? notifLastAskedAt,
    bool? notifAccepted,
    Set<String>? seenPromoIds,
    DateTime? ratingLastShownAt,
    int? ratingCloseCount,
    bool? rated,
  }) {
    return PopupState(
      installedAt: installedAt ?? this.installedAt,
      notifAskCount: notifAskCount ?? this.notifAskCount,
      notifLastAskedAt: notifLastAskedAt ?? this.notifLastAskedAt,
      notifAccepted: notifAccepted ?? this.notifAccepted,
      seenPromoIds: seenPromoIds ?? this.seenPromoIds,
      ratingLastShownAt: ratingLastShownAt ?? this.ratingLastShownAt,
      ratingCloseCount: ratingCloseCount ?? this.ratingCloseCount,
      rated: rated ?? this.rated,
    );
  }
}

/// Facts about this launch that are not stored with the popup state.
class PopupInputs {
  const PopupInputs({
    required this.needsNotificationPermission,
    required this.newestPromoId,
    required this.salesCount,
  });

  /// Android 13+ and POST_NOTIFICATIONS not granted yet.
  final bool needsNotificationPermission;

  /// Id of the newest active promo, or null when there is none.
  final String? newestPromoId;

  final int salesCount;
}

class PopupPolicy {
  const PopupPolicy._();

  static const Duration notifRetryAfter = Duration(days: 7);
  static const int notifMaxAsks = 3;

  static const Duration ratingMinAge = Duration(days: 7);
  static const int ratingMinSales = 10;
  static const Duration ratingInterval = Duration(days: 30);
  static const int ratingMaxCloses = 2;

  /// The single popup to show this launch, by priority: notification
  /// permission, then promo, then rating. Null means show nothing.
  static PopupKind? choose(PopupState s, PopupInputs i, DateTime now) {
    if (shouldAskNotification(s, i, now))
      return PopupKind.notificationPermission;
    if (shouldShowPromo(s, i)) return PopupKind.promo;
    if (shouldShowRating(s, i, now)) return PopupKind.rating;
    return null;
  }

  static bool shouldAskNotification(
    PopupState s,
    PopupInputs i,
    DateTime now,
  ) {
    if (!i.needsNotificationPermission) return false;
    if (s.notifAccepted || s.notifAskCount >= notifMaxAsks) return false;
    final last = s.notifLastAskedAt;
    return last == null || !now.isBefore(last.add(notifRetryAfter));
  }

  static bool shouldShowPromo(PopupState s, PopupInputs i) {
    final id = i.newestPromoId;
    return id != null && !s.seenPromoIds.contains(id);
  }

  static bool shouldShowRating(PopupState s, PopupInputs i, DateTime now) {
    if (s.rated || s.ratingCloseCount >= ratingMaxCloses) return false;
    final installed = s.installedAt;
    if (installed == null || now.isBefore(installed.add(ratingMinAge))) {
      return false;
    }
    if (i.salesCount < ratingMinSales) return false;
    final last = s.ratingLastShownAt;
    return last == null || !now.isBefore(last.add(ratingInterval));
  }

  // --- State transitions ----------------------------------------------------

  /// The explainer sheet was shown. [accepted] is true for "অনুমতি দিন".
  static PopupState recordNotificationAsked(
    PopupState s,
    DateTime now, {
    required bool accepted,
  }) {
    return s.copyWith(
      notifAskCount: s.notifAskCount + 1,
      notifLastAskedAt: now,
      notifAccepted: s.notifAccepted || accepted,
    );
  }

  static PopupState recordPromoSeen(PopupState s, String promoId) {
    return s.copyWith(seenPromoIds: {...s.seenPromoIds, promoId});
  }

  static PopupState recordRatingShown(PopupState s, DateTime now) {
    return s.copyWith(ratingLastShownAt: now);
  }

  static PopupState recordRated(PopupState s) => s.copyWith(rated: true);

  static PopupState recordRatingClosed(PopupState s) {
    return s.copyWith(ratingCloseCount: s.ratingCloseCount + 1);
  }
}
