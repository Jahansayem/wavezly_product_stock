import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/services/popup_policy.dart';

void main() {
  final t0 = DateTime(2026, 1, 1, 10);
  DateTime day(int n) => t0.add(Duration(days: n));

  PopupInputs inputs({bool notif = false, String? promo, int sales = 0}) =>
      PopupInputs(
        needsNotificationPermission: notif,
        newestPromoId: promo,
        salesCount: sales,
      );

  final eligibleRating = PopupState(installedAt: t0);

  group('priority', () {
    test('notification beats promo beats rating', () {
      final all = inputs(notif: true, promo: 'p1', sales: 50);
      expect(
        PopupPolicy.choose(eligibleRating, all, day(8)),
        PopupKind.notificationPermission,
      );
      expect(
        PopupPolicy.choose(
          eligibleRating,
          inputs(promo: 'p1', sales: 50),
          day(8),
        ),
        PopupKind.promo,
      );
      expect(
        PopupPolicy.choose(eligibleRating, inputs(sales: 50), day(8)),
        PopupKind.rating,
      );
    });

    test('nothing due means no popup', () {
      expect(PopupPolicy.choose(const PopupState(), inputs(), t0), isNull);
    });
  });

  group('notification permission', () {
    test('skipped when not needed (below Android 13 or granted)', () {
      expect(
        PopupPolicy.shouldAskNotification(
          const PopupState(),
          inputs(),
          t0,
        ),
        isFalse,
      );
    });

    test('after "পরে" asks again only after 7 days, at most 3 times', () {
      var s = const PopupState();
      final need = inputs(notif: true);
      var now = t0;

      expect(PopupPolicy.shouldAskNotification(s, need, now), isTrue);
      s = PopupPolicy.recordNotificationAsked(s, now, accepted: false);

      now = now.add(const Duration(days: 6, hours: 23));
      expect(PopupPolicy.shouldAskNotification(s, need, now), isFalse);
      now = s.notifLastAskedAt!.add(const Duration(days: 7));
      expect(PopupPolicy.shouldAskNotification(s, need, now), isTrue);
      s = PopupPolicy.recordNotificationAsked(s, now, accepted: false);

      now = now.add(const Duration(days: 7));
      expect(PopupPolicy.shouldAskNotification(s, need, now), isTrue);
      s = PopupPolicy.recordNotificationAsked(s, now, accepted: false);
      expect(s.notifAskCount, 3);

      now = now.add(const Duration(days: 365));
      expect(PopupPolicy.shouldAskNotification(s, need, now), isFalse);
    });

    test('never again after "অনুমতি দিন"', () {
      final s = PopupPolicy.recordNotificationAsked(
        const PopupState(),
        t0,
        accepted: true,
      );
      expect(
        PopupPolicy.shouldAskNotification(s, inputs(notif: true), day(30)),
        isFalse,
      );
    });
  });

  group('promo', () {
    test('no promo row means no dialog', () {
      expect(
        PopupPolicy.shouldShowPromo(const PopupState(), inputs()),
        isFalse,
      );
    });

    test('once per promo id; a new id shows again', () {
      var s = const PopupState();
      expect(PopupPolicy.shouldShowPromo(s, inputs(promo: 'a')), isTrue);
      s = PopupPolicy.recordPromoSeen(s, 'a');
      expect(PopupPolicy.shouldShowPromo(s, inputs(promo: 'a')), isFalse);
      expect(PopupPolicy.shouldShowPromo(s, inputs(promo: 'b')), isTrue);
    });
  });

  group('rating', () {
    bool due(PopupState s, DateTime now, {int sales = 10}) =>
        PopupPolicy.shouldShowRating(s, inputs(sales: sales), now);

    test('needs 7 days since install and 10 sales', () {
      expect(due(const PopupState(), day(30)), isFalse, reason: 'no install');
      expect(due(eligibleRating, day(6)), isFalse);
      expect(due(eligibleRating, day(7)), isTrue);
      expect(due(eligibleRating, day(7), sales: 9), isFalse);
    });

    test('at most once every 30 days', () {
      final s = PopupPolicy.recordRatingShown(eligibleRating, day(7));
      expect(due(s, day(36)), isFalse);
      expect(due(s, day(37)), isTrue);
    });

    test('never again after rating', () {
      final s = PopupPolicy.recordRated(
        PopupPolicy.recordRatingShown(eligibleRating, day(7)),
      );
      expect(due(s, day(400)), isFalse);
    });

    test('never again after closing twice', () {
      var s = PopupPolicy.recordRatingShown(eligibleRating, day(7));
      s = PopupPolicy.recordRatingClosed(s);
      expect(due(s, day(37)), isTrue);
      s = PopupPolicy.recordRatingClosed(
        PopupPolicy.recordRatingShown(s, day(37)),
      );
      expect(due(s, day(400)), isFalse);
    });
  });
}
