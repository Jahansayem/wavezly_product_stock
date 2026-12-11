import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wavezly/screens/training/training_call_tab.dart';
import 'package:wavezly/services/training_booking_service.dart';

import '../../widgets/hk/_harness.dart';

void main() {
  hkSetUp();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('asks first, books once, then disables the button',
      (tester) async {
    var inserts = 0;
    await pumpHk(
      tester,
      TrainingCallTab(
        service: TrainingBookingService(
          isOnline: () async => true,
          fetchHasOpen: () async => false,
          insert: (_) async => inserts++,
          userPhone: () async => '+8801700000000',
          userId: () => 'user-1',
          shopId: () => null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('+8809649132132'), findsNothing,
        reason: 'the number is part of the body text',);
    expect(find.textContaining('+8809649132132', findRichText: true),
        findsOneWidget,);

    await tester.tap(find.text('ট্রেনিং বুক করুন'));
    await tester.pumpAndSettle();
    expect(find.text('ট্রেনিং কল বুক করবেন?'), findsOneWidget);
    expect(find.text('আমাদের টিম +8801700000000 নম্বরে কল করবে'),
        findsOneWidget,);

    // বাতিল sends nothing.
    await tester.tap(find.text('বাতিল'));
    await tester.pumpAndSettle();
    expect(inserts, 0);

    await tester.tap(find.text('ট্রেনিং বুক করুন'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('বুক করুন'));
    await tester.pumpAndSettle();
    expect(inserts, 1);
    expect(find.text('অনুরোধ পাঠানো হয়েছে'), findsOneWidget);
    expect(find.text('আমরা শীঘ্রই আপনাকে কল করব'), findsOneWidget);

    await tester.tap(find.text('অনুরোধ পাঠানো হয়েছে'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing, reason: 'button disabled');
  });

  testWidgets('an open booking keeps the button disabled on reopen',
      (tester) async {
    await pumpHk(
      tester,
      TrainingCallTab(
        service: TrainingBookingService(
          isOnline: () async => true,
          fetchHasOpen: () async => true,
          insert: (_) async {},
          userPhone: () async => null,
          userId: () => 'user-1',
          shopId: () => null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('অনুরোধ পাঠানো হয়েছে'), findsOneWidget);
  });
}
