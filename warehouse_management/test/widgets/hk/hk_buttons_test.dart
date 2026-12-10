import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/hk/hk.dart';

import '_harness.dart';

void main() {
  hkSetUp();

  testWidgets('buttons are 48dp, full width, variant colour', (tester) async {
    var taps = 0;
    await pumpHk(
      tester,
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          children: [
            HkPrimaryButton(
              label: 'ক্যাশ ইন',
              icon: Icons.add_circle_outline,
              variant: HkButtonVariant.success,
              onPressed: () => taps++,
            ),
            HkOutlinedButton(
              label: 'বাতিল',
              variant: HkButtonVariant.danger,
              onPressed: () {},
            ),
          ],
        ),
      ),
    );
    final primary = tester.getSize(find.byType(HkPrimaryButton));
    expect(primary, const Size(384, 48));
    expect(tester.getSize(find.byType(HkOutlinedButton)).height, 48);
    final material = tester.widget<Material>(find
        .descendant(
            of: find.byType(HkPrimaryButton), matching: find.byType(Material))
        .first);
    expect(material.color, ColorPalette.success);
    await tester.tap(find.text('ক্যাশ ইন'));
    expect(taps, 1);
  });

  testWidgets('bottom action bar: two equal buttons, 8dp padding',
      (tester) async {
    await pumpHk(
      tester,
      const SizedBox(),
      bottom: HkBottomActionBar(children: [
        HkPrimaryButton(label: 'A', onPressed: () {}),
        HkPrimaryButton(label: 'B', onPressed: () {}),
      ]),
    );
    final a = tester.getRect(find.widgetWithText(HkPrimaryButton, 'A'));
    final b = tester.getRect(find.widgetWithText(HkPrimaryButton, 'B'));
    expect(a.left, 8);
    expect(b.right, 392);
    expect(b.left - a.right, 8);
    expect(a.width, b.width);
    expect(tester.getSize(find.byType(HkBottomActionBar)).height, 64);
  });

  testWidgets('outlined button: trailing icon sits after the label',
      (tester) async {
    var taps = 0;
    await pumpHk(
      tester,
      Padding(
        padding: const EdgeInsets.all(8),
        child: HkOutlinedButton(
          label: 'প্রোডাক্ট যুক্ত করুন',
          trailingIcon: Icons.chevron_right,
          onPressed: () => taps++,
        ),
      ),
    );
    final label = tester.getRect(find.text('প্রোডাক্ট যুক্ত করুন'));
    final icon = tester.getRect(find.byIcon(Icons.chevron_right));
    expect(icon.left, greaterThanOrEqualTo(label.right));
    expect(tester.getSize(find.byType(HkOutlinedButton)).height, 48);
    await tester.tap(find.byType(HkOutlinedButton));
    expect(taps, 1);
  });
}
