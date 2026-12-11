import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wavezly/services/popup_coordinator.dart';
import 'package:wavezly/services/popup_policy.dart';
import 'package:wavezly/services/promo_service.dart';

/// Fake clock and fake launch inputs; each [launch] is a new app process
/// (a fresh coordinator) over the same SharedPreferences.
class _Device {
  DateTime now = DateTime(2026, 1, 1, 9);
  bool needsNotif = false;
  AppPromo? promo;
  int sales = 0;
  int promoFetches = 0;

  PopupCoordinator launch() => PopupCoordinator(
        now: () => now,
        needsNotificationPermission: () async => needsNotif,
        fetchPromo: () async {
          promoFetches++;
          return promo;
        },
        countSales: () async => sales,
        isBlocked: () => false,
      );

  void advance(Duration d) => now = now.add(d);
}

void main() {
  late _Device device;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    device = _Device();
  });

  test('at most one popup per launch', () async {
    device
      ..needsNotif = true
      ..promo = const AppPromo(id: 'p1', title: 'Offer');
    final c = device.launch();
    final first = await c.decideForLaunch();
    expect(first?.kind, PopupKind.notificationPermission);
    expect(await c.decideForLaunch(), isNull);
    expect(device.promoFetches, 0, reason: 'promo not fetched when not needed');
  });

  test('a full run: notification, then promo, then rating', () async {
    device
      ..needsNotif = true
      ..promo = const AppPromo(id: 'p1', title: 'Offer')
      ..sales = 12;

    // Launch 1: notification explainer; user taps পরে.
    var c = device.launch();
    expect((await c.decideForLaunch())?.kind, PopupKind.notificationPermission);
    await c.recordNotificationAsked(accepted: false);

    // Launch 2 (next day): notification waits 7 days, so the promo shows.
    device.advance(const Duration(days: 1));
    c = device.launch();
    final promo = await c.decideForLaunch();
    expect(promo?.kind, PopupKind.promo);
    expect(promo?.promo?.id, 'p1');
    await c.recordPromoSeen('p1');

    // Launch 3: promo seen, install only 1 day old: nothing.
    device.advance(const Duration(hours: 1));
    c = device.launch();
    expect(await c.decideForLaunch(), isNull);

    // Day 8: notification is due again before the rating.
    device.advance(const Duration(days: 7));
    c = device.launch();
    expect((await c.decideForLaunch())?.kind, PopupKind.notificationPermission);
    await c.recordNotificationAsked(accepted: true);

    // Next launch: rating (install 8 days old, 12 sales).
    device.advance(const Duration(minutes: 5));
    c = device.launch();
    expect((await c.decideForLaunch())?.kind, PopupKind.rating);
    await c.recordRatingShown();
    await c.recordRatingClosed();

    // Within 30 days: nothing. After 30 days: rating again; closed twice,
    // never again.
    device.advance(const Duration(days: 29));
    c = device.launch();
    expect(await c.decideForLaunch(), isNull);
    device.advance(const Duration(days: 1));
    c = device.launch();
    expect((await c.decideForLaunch())?.kind, PopupKind.rating);
    await c.recordRatingShown();
    await c.recordRatingClosed();
    device.advance(const Duration(days: 90));
    c = device.launch();
    expect(await c.decideForLaunch(), isNull);
  });

  test('install date is set on the first run and kept', () async {
    final first = device.now;
    await device.launch().decideForLaunch();
    device.advance(const Duration(days: 3));
    await device.launch().decideForLaunch();
    final state = await device.launch().loadState();
    expect(state.installedAt, first);
  });

  test('state round-trips through SharedPreferences', () async {
    final c = device.launch();
    await c.decideForLaunch();
    await c.recordNotificationAsked(accepted: false);
    await c.recordPromoSeen('x');
    await c.recordRatingShown();
    await c.recordRated();
    final s = await device.launch().loadState();
    expect(s.notifAskCount, 1);
    expect(s.notifLastAskedAt, device.now);
    expect(s.seenPromoIds, {'x'});
    expect(s.ratingLastShownAt, device.now);
    expect(s.rated, isTrue);
  });

  test('resetForDebug clears every popup key and the launch flag', () async {
    SharedPreferences.setMockInitialValues({'other_key': 'kept'});
    device.promo = const AppPromo(id: 'p1', title: 'Offer');
    final c = device.launch();
    expect((await c.decideForLaunch())?.kind, PopupKind.promo);
    await c.recordPromoSeen('p1');
    expect(await c.decideForLaunch(), isNull);

    await c.resetForDebug();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys().where((k) => k.startsWith('popup_')), isEmpty);
    expect(prefs.getString('other_key'), 'kept');
    expect((await c.decideForLaunch())?.kind, PopupKind.promo);
  });

  test('PromoService picks the newest row the app version can show', () async {
    final svc = PromoService(
      fetcher: () async => [
        {'id': 'new', 'title': 'New', 'min_app_version': '2.0.0'},
        {'id': 'old', 'title': 'Old', 'min_app_version': '1.1.0'},
      ],
      appVersion: () async => '1.1.6',
    );
    expect((await svc.fetchNewestActivePromo())?.id, 'old');
    expect(PromoService.compareVersions('1.10.0', '1.9.9'), 1);
    expect(PromoService.compareVersions('1.1.6+6', '1.1.6'), 0);
    final empty = PromoService(
      fetcher: () async => [],
      appVersion: () async => '1.0.0',
    );
    expect(await empty.fetchNewestActivePromo(), isNull);
  });
}
