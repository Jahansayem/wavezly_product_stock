import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/widgets/main_bottom_nav_bar.dart';

import '_harness.dart';

void main() {
  hkSetUp();

  testWidgets('search field: 50dp, inline filter, outside barcode',
      (tester) async {
    var filters = 0;
    var scans = 0;
    await pumpHk(
      tester,
      Padding(
        padding: const EdgeInsets.all(8),
        child: HkSearchField(
          hint: 'খুঁজুন',
          onFilter: () => filters++,
          onBarcode: () => scans++,
        ),
      ),
    );
    expect(tester.getSize(find.byType(TextField)).height, 50);
    expect(find.text('ফিল্টার'), findsOneWidget);
    // Filter is inside the field, barcode is outside to its right.
    final field = tester.getRect(find.byType(TextField));
    expect(field.contains(tester.getCenter(find.text('ফিল্টার'))), isTrue);
    expect(tester.getRect(find.byType(HkIconButton)).left,
        greaterThan(field.right));
    await tester.tap(find.text('ফিল্টার'));
    await tester.tap(find.byType(HkIconButton));
    expect((filters, scans), (1, 1));
  });

  testWidgets('bottom nav: 3 equal cells, selected amber + top line',
      (tester) async {
    var index = 1;
    await pumpHk(
      tester,
      const SizedBox(),
      bottom: StatefulBuilder(
        builder: (context, setState) => MainBottomNavBar(
          currentIndex: index,
          onTap: (i) => setState(() => index = i),
        ),
      ),
    );
    final cells = [
      for (var i = 0; i < 3; i++)
        tester.getRect(find.byKey(ValueKey('hk-nav-$i')))
    ];
    expect(cells[0].width, closeTo(400 / 3, 0.01));
    expect(cells[1].width, cells[0].width);
    BoxDecoration decoOf(int i) => tester
        .widget<Ink>(find.descendant(
            of: find.byKey(ValueKey('hk-nav-$i')), matching: find.byType(Ink)))
        .decoration! as BoxDecoration;
    expect(decoOf(1).color, HkBottomNav.selectedBackground);
    expect((decoOf(1).border! as Border).top.color, HkBottomNav.selectedLine);
    expect((decoOf(1).border! as Border).top.width, 2);
    expect(decoOf(0).color, isNot(HkBottomNav.selectedBackground));
    expect(tester.getSize(find.byIcon(Icons.home_outlined)).width, 25);

    await tester.tap(find.text('বাড়তি আয়'));
    await tester.pump();
    expect(index, 2);
    expect(decoOf(2).color, HkBottomNav.selectedBackground);
  });
}
