import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/widgets/hk/hk.dart';

import '_harness.dart';

void main() {
  hkSetUp();

  testWidgets('draws 22dp by default in a >=48dp tap area', (tester) async {
    var taps = 0;
    await pumpHk(
      tester,
      Center(
        child: HkIconButton(
            icon: Icons.help_outline, tooltip: 'Help', onPressed: () => taps++),
      ),
    );
    expect(tester.getSize(find.byIcon(Icons.help_outline)), const Size(22, 22));
    final box = tester.getSize(find.byType(HkIconButton));
    expect(box.width, greaterThanOrEqualTo(48));
    expect(box.height, greaterThanOrEqualTo(48));
    // A tap near the edge of the 48dp area still counts.
    final r = tester.getRect(find.byType(HkIconButton));
    await tester.tapAt(r.centerLeft + const Offset(2, 0));
    expect(taps, 1);
  });

  testWidgets('tooltip is the semantics label', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpHk(
      tester,
      Center(
        child: HkIconButton(
            icon: Icons.more_vert, tooltip: 'More', filled: true, onPressed: () {}),
      ),
    );
    expect(find.bySemanticsLabel('More'), findsOneWidget);
    handle.dispose();
  });
}
