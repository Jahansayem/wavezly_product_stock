import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/billing_entitlement.dart';
import 'package:wavezly/services/billing_access_service.dart';
import 'package:wavezly/widgets/hk/hk_subscription_hint.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  final s = AppStrings(const Locale('en'));
  final notifier = BillingAccessService.instance.entitlementNotifier;
  tearDown(() => notifier.value = null);

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: [AppStrings.delegate],
          home: Scaffold(body: HkSubscriptionHint()),
        ),
      );

  testWidgets('hidden for an active subscription', (tester) async {
    notifier.value =
        const BillingEntitlement(status: 'active', readOnly: false);
    await pump(tester);
    expect(find.byType(InkWell), findsNothing);
  });

  testWidgets('shown on trial, 48dp tall', (tester) async {
    notifier.value =
        const BillingEntitlement(status: 'trialing', readOnly: false);
    await pump(tester);
    expect(find.textContaining(s.subHintLink, findRichText: true),
        findsOneWidget);
    expect(tester.getSize(find.byType(InkWell)).height,
        greaterThanOrEqualTo(48));
  });
}
