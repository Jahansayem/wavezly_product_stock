import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/widgets/hk/hk.dart';

import '_harness.dart';

void main() {
  hkSetUp();

  testWidgets('64dp, back tap area at x=8, title at x=64', (tester) async {
    var backs = 0;
    await pumpHk(
      tester,
      const SizedBox(),
      appBar: HkAppBar(title: 'ক্যাশবক্স', onBack: () => backs++),
    );
    expect(tester.getSize(find.byType(HkAppBar)).height, 64);
    final back = tester.getRect(find.byType(HkIconButton));
    expect(back.left, 8);
    expect(back.width, 48);
    expect(tester.getSize(find.byIcon(Icons.arrow_back)).width, 22);
    expect(tester.getTopLeft(find.text('ক্যাশবক্স')).dx, 64);
    await tester.tap(find.byType(HkIconButton));
    expect(backs, 1);
  });

  testWidgets('no back button on a root route', (tester) async {
    await pumpHk(tester, const SizedBox(),
        appBar: const HkAppBar(title: 'হোম'));
    expect(find.byIcon(Icons.arrow_back), findsNothing);
    expect(tester.getTopLeft(find.text('হোম')).dx, 64);
  });

  testWidgets('HkHomeHeader is 69dp with backup chip and three actions',
      (tester) async {
    var backups = 0;
    var settings = 0;
    await pumpHk(
      tester,
      const SizedBox(),
      appBar: HkHomeHeader(
        shopName: 'রহিম স্টোর',
        lastBackup: 'আজ ১০:৩০',
        onBackup: () => backups++,
        onSettings: () => settings++,
      ),
    );
    expect(tester.getSize(find.byType(HkHomeHeader)).height, 69);
    expect(find.text('সর্বশেষ ব্যাকআপঃ\nআজ ১০:৩০'), findsOneWidget);
    expect(find.byType(HkIconButton), findsNWidgets(3));
    expect(tester.getSize(find.byIcon(Icons.settings_outlined)).width, 26);
    await tester.tap(find.text('ডাটা ব্যাকআপ'));
    await tester.tap(find.byIcon(Icons.settings_outlined));
    expect(backups, 1);
    expect(settings, 1);
  });
}
