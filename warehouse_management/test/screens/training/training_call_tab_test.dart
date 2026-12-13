import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wavezly/screens/training/training_call_tab.dart';
import 'package:wavezly/services/training_booking_service.dart';

import '../../widgets/hk/_harness.dart';

String _day(int offset) =>
    dateKeyOf(DateTime.now().add(Duration(days: offset)));

void main() {
  hkSetUp();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('books a slot, then shows the booking with a cancel button',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final sent = <Map<String, dynamic>>[];
    Map<String, dynamic>? open;
    var cancels = 0;
    final service = TrainingBookingService(
      isOnline: () async => true,
      fetchAvailability: (_) async => [
        {
          'slot_id': 'full',
          'slot_date': _day(1),
          'start_time': '10:00',
          'end_time': '12:00',
          'capacity': 3,
          'booked': 3,
        },
        {
          'slot_id': 'free',
          'slot_date': _day(1),
          'start_time': '15:00',
          'end_time': '17:00',
          'capacity': 3,
          'booked': 1,
        },
      ],
      fetchOpenBooking: () async => open,
      fetchEverBooked: () async => open != null,
      bookRpc: (p) async {
        sent.add(p);
        open = {
          'id': 'b-1',
          'status': 'requested',
          'slot_date': p['p_date'],
          'slot_start': '15:00:00',
          'slot_end': '17:00:00',
        };
      },
      cancelRpc: () async => cancels++,
      userPhone: () async => '+8801700000000',
      userId: () => 'user-1',
      shopId: () => null,
    );

    await pumpHk(tester, TrainingCallTab(service: service));
    await tester.pumpAndSettle();
    expect(find.textContaining('+8809649132132', findRichText: true),
        findsOneWidget,);

    await tester.tap(find.byKey(const ValueKey('training-book')));
    await tester.pumpAndSettle();

    // Tomorrow is picked (its only free slot), the full slot is disabled.
    expect(find.text('আগামীকাল'), findsOneWidget);
    expect(find.text('পূর্ণ'), findsOneWidget);
    expect(find.text('২টি জায়গা খালি'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('slot-full')));
    await tester.pump();
    final book = find.byKey(const ValueKey('slot-book'));
    expect(
      tester.widget<FilledButton>(
        find.descendant(of: book, matching: find.byType(FilledButton)),
      ).onPressed,
      isNull,
      reason: 'nothing picked yet',
    );

    await tester.tap(find.byKey(const ValueKey('slot-free')));
    await tester.pump();
    await tester.tap(book);
    await tester.pumpAndSettle();

    expect(sent.single['p_slot_id'], 'free');
    expect(sent.single['p_phone'], '+8801700000000');
    expect(find.text('আপনার ট্রেনিং কল'), findsOneWidget);
    expect(find.text('অপেক্ষমাণ'), findsOneWidget);
    expect(find.textContaining('বিকেল ৩টা – ৫টা'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('training-cancel')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('বাতিল করুন').last);
    await tester.pumpAndSettle();
    expect(cancels, 1);
    expect(find.byKey(const ValueKey('training-book')), findsOneWidget);
  });

  testWidgets('offline shows a retry message instead of slots',
      (tester) async {
    await pumpHk(
      tester,
      TrainingCallTab(
        service: TrainingBookingService(
          isOnline: () async => false,
          fetchOpenBooking: () async => null,
          userPhone: () async => null,
          userId: () => 'user-1',
          shopId: () => null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('training-book')));
    await tester.pumpAndSettle();
    expect(find.text('ইন্টারনেট সংযোগ প্রয়োজন'), findsOneWidget);
    expect(find.text('আবার চেষ্টা করুন'), findsOneWidget);
  });

  testWidgets('a server error is not reported as offline', (tester) async {
    await pumpHk(
      tester,
      TrainingCallTab(
        service: TrainingBookingService(
          isOnline: () async => true,
          fetchAvailability: (_) async => throw Exception('404'),
          fetchOpenBooking: () async => null,
          userPhone: () async => null,
          userId: () => 'user-1',
          shopId: () => null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('training-book')));
    await tester.pumpAndSettle();
    expect(find.text('স্লট দেখানো যাচ্ছে না'), findsOneWidget);
    expect(find.text('ইন্টারনেট সংযোগ প্রয়োজন'), findsNothing);
  });
}
