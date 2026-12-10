import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/widgets/hk/hk.dart';

import '_harness.dart';

void main() {
  hkSetUp();

  testWidgets('shows texts and fires ‹ ›', (tester) async {
    var prev = 0;
    var next = 0;
    await pumpHk(
      tester,
      HkDateRangeBar(
        dateRangeText: '১ জানুয়ারী - ৩১ ডিসেম্বর ২০২৬',
        label: 'মোট বিক্রি',
        amount: '৫,০০০ ৳',
        badge: const HkBadgePill('বর্তমান বছর'),
        onPrevious: () => prev++,
        onNext: () => next++,
      ),
    );
    expect(find.text('মোট বিক্রি'), findsOneWidget);
    expect(find.text('৫,০০০ ৳'), findsOneWidget);
    expect(find.text('বর্তমান বছর'), findsOneWidget);
    final label = tester.widget<Text>(find.text('মোট বিক্রি'));
    expect(label.style?.color, HkDateRangeBar.labelColor);
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.tap(find.byIcon(Icons.chevron_right));
    expect((prev, next), (1, 1));
    expect(tester.getSize(find.byType(HkIconButton).first).width, 48);
  });

  testWidgets('arrows are disabled without callbacks', (tester) async {
    await pumpHk(
      tester,
      const HkDateRangeBar(dateRangeText: 'সব সময়', label: 'ব্যালেন্স', amount: '০ ৳'),
    );
    await tester.tap(find.byIcon(Icons.chevron_left));
    expect(tester.takeException(), isNull);
  });
}
