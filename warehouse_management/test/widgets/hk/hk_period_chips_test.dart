import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/hk/hk.dart';

import '_harness.dart';

void main() {
  hkSetUp();

  testWidgets('5 equal segments, 48dp tap, 30dp drawn, selection',
      (tester) async {
    HkPeriod? picked;
    await pumpHk(
      tester,
      Padding(
        padding: const EdgeInsets.all(8),
        child: HkPeriodChips(
            selected: HkPeriod.year, onChanged: (p) => picked = p),
      ),
    );
    final widths = [
      for (final p in HkPeriod.values) tester.getSize(find.byKey(ValueKey(p)))
    ];
    for (final s in widths) {
      expect(s.width, closeTo(widths.first.width, 0.01));
      expect(s.height, 48);
    }
    for (final label in ['দিন', 'মাস', 'বছর', 'সব সময়', 'কাস্টম']) {
      expect(find.text(label), findsOneWidget);
    }
    // Drawn chip is 30dp tall.
    final drawn = tester.widget<Container>(find
        .descendant(
            of: find.byKey(const ValueKey(HkPeriod.year)),
            matching: find.byType(Container))
        .first);
    expect(drawn.constraints?.maxHeight, 30);
    expect((drawn.decoration! as BoxDecoration).color, ColorPalette.primary);

    // Tapping the top edge of the 48dp area (outside the 30dp chip) works.
    final r = tester.getRect(find.byKey(const ValueKey(HkPeriod.allTime)));
    await tester.tapAt(r.topCenter + const Offset(0, 2));
    expect(picked, HkPeriod.allTime);
  });
}
