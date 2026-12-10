import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/hk/hk.dart';

import '_harness.dart';

HkTile _tile(String label, [VoidCallback? onTap]) => HkTile(
      icon: const Icon(Icons.inventory_2_outlined, size: HkTile.defaultIconSize),
      label: label,
      onTap: onTap,
    );

void main() {
  hkSetUp();

  testWidgets('tile label: 2 lines max with ellipsis; filled style',
      (tester) async {
    await pumpHk(
      tester,
      const Center(
        child: SizedBox(
          width: 99,
          child: HkTile(
            icon: Icon(Icons.store, size: HkTile.defaultIconSize),
            label: 'অনেক লম্বা একটা নাম যা দুই লাইনে আঁটবে না কোনোভাবেই',
            onTap: null,
            style: HkTileStyle.filled,
          ),
        ),
      ),
    );
    final text = tester.widget<Text>(find.byType(Text));
    expect(text.maxLines, 2);
    expect(text.overflow, TextOverflow.ellipsis);
    expect(tester.getSize(find.byType(HkTile)).height, greaterThanOrEqualTo(77));
    final box = tester.widget<Container>(find
        .descendant(of: find.byType(HkTile), matching: find.byType(Container))
        .first);
    final deco = box.decoration! as BoxDecoration;
    expect(deco.color, ColorPalette.surface);
    expect(deco.boxShadow, ColorPalette.cardShadow);
  });

  testWidgets('section card: 31dp header, 4 columns, 77dp pitch',
      (tester) async {
    var tapped = '';
    await pumpHk(
      tester,
      SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: HkSectionCard(
            title: 'বিক্রি',
            tiles: [
              for (var i = 0; i < 6; i++) _tile('T$i', () => tapped = 'T$i'),
            ],
          ),
        ),
      ),
    );
    expect(find.text('বিক্রি'), findsOneWidget);
    final t0 = tester.getRect(find.widgetWithText(HkTile, 'T0'));
    final t1 = tester.getRect(find.widgetWithText(HkTile, 'T1'));
    final t4 = tester.getRect(find.widgetWithText(HkTile, 'T4'));
    expect(t1.left - t0.left, closeTo(384 / 4, 0.01));
    expect(t4.left, t0.left);
    expect(t4.top - t0.top, 77);
    expect(t0.top - tester.getTopLeft(find.byType(HkSectionCard)).dy,
        31 + 1 + 4);
    await tester.tap(find.text('T4'));
    expect(tapped, 'T4');
  });

  testWidgets('tile iconSize sets the icon box (কেনা/বেচা use 28)',
      (tester) async {
    await pumpHk(
      tester,
      const Center(
        child: SizedBox(
          width: 182,
          child: HkTile(
            icon: Icon(Icons.add_shopping_cart, size: 28),
            label: 'কেনা',
            onTap: null,
            style: HkTileStyle.filled,
            iconSize: 28,
          ),
        ),
      ),
    );
    final iconBox = find.ancestor(
      of: find.byIcon(Icons.add_shopping_cart),
      matching: find.byType(SizedBox),
    );
    expect(tester.getSize(iconBox.first), const Size(28, 28));
    expect(const HkTile(icon: SizedBox(), label: 'x', onTap: null).iconSize,
        HkTile.defaultIconSize);
  });
}
