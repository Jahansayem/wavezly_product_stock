import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/screens/debug/hk_icon_gallery_screen.dart';
import 'package:wavezly/widgets/hk/hk_icon.dart';

void main() {
  setUp(() => HkIcon.debugSetAssets(<String>{}));
  tearDown(() => HkIcon.debugSetAssets(null));

  testWidgets('every HkIcons value renders its fallback at the drawn size',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Wrap(
              children: [for (final i in HkIcons.values) HkIcon(i)],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final value in HkIcons.values) {
      final finder = find.descendant(
        of: find.byWidgetPredicate((w) => w is HkIcon && w.icon == value),
        matching: find.byType(Icon),
      );
      expect(finder, findsOneWidget, reason: value.name);
      final icon = tester.widget<Icon>(finder);
      expect(icon.icon, value.fallback, reason: value.name);
      expect(icon.size, value.kind.defaultSize, reason: value.name);
      expect(icon.color, HkIcon.primaryColor, reason: value.name);
    }
  });

  testWidgets('explicit size and colour are used by the fallback',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: HkIcon(HkIcons.cashbox, size: 36, color: Colors.red),
      ),
    );
    await tester.pumpAndSettle();
    final icon = tester.widget<Icon>(find.byType(Icon));
    expect(icon.size, 36);
    expect(icon.color, Colors.red);
  });

  testWidgets('a bundled SVG replaces the fallback', (tester) async {
    HkIcon.debugSetAssets({HkIcons.cashbox.assetPath});
    await tester.pumpWidget(
      const MaterialApp(home: HkIcon(HkIcons.cashbox)),
    );
    expect(find.byType(Icon), findsNothing);
  });

  test('file names are unique snake_case', () {
    final names = HkIcons.values.map((i) => i.fileName).toList();
    expect(names.toSet().length, names.length);
    for (final n in names) {
      expect(RegExp(r'^[a-z0-9_]+$').hasMatch(n), isTrue, reason: n);
    }
  });

  test('docs/icon-brief.md lists every file name', () {
    final brief = File('docs/icon-brief.md').readAsStringSync();
    for (final i in HkIcons.values) {
      expect(brief, contains('`${i.fileName}.svg`'), reason: i.fileName);
    }
  });

  testWidgets('gallery shows one entry per icon', (tester) async {
    tester.view.physicalSize = const Size(1200, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: HkIconGalleryScreen()));
    await tester.pumpAndSettle();
    for (final i in HkIcons.values) {
      expect(
        find.byKey(ValueKey('hk-gallery-${i.fileName}')),
        findsOneWidget,
        reason: i.fileName,
      );
    }
    expect(find.text('fallback'), findsNWidgets(HkIcons.values.length));
  });

  testWidgets('real manifest resolves even when the bundle has cached it',
      (tester) async {
    // A cached manifest comes back as a SynchronousFuture; the lookup used to
    // chain catchError() on it, which never completes, so icons never drew.
    HkIcon.debugSetAssets(null);
    final has = await tester.runAsync(() async {
      await AssetManifest.loadFromAssetBundle(rootBundle); // warm the cache
      return HkIcon.hasArtwork(HkIcons.cashbox)
          .timeout(const Duration(seconds: 5));
    });
    expect(has, isFalse); // no SVGs are bundled yet
  });
}
