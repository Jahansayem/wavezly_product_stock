import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/screens/debug/hk_icon_gallery_screen.dart';
import 'package:wavezly/widgets/hk/hk_icon.dart';

void main() {
  tearDown(() => HkIcon.debugSetAssets(null));

  test('52 values, each with its bundled SVG, and no SVG without a value', () {
    expect(HkIcons.values.length, 52);
    final files = Directory('assets/icons/hk')
        .listSync()
        .map((e) => e.uri.pathSegments.last)
        .where((n) => n.endsWith('.svg'))
        .map((n) => n.substring(0, n.length - 4))
        .toSet();
    final names = HkIcons.values.map((i) => i.fileName).toSet();
    expect(names.length, HkIcons.values.length, reason: 'unique file names');
    expect(files, names);
  });

  test('enum names are the camelCase form of the snake_case file names', () {
    for (final i in HkIcons.values) {
      final camel = i.fileName.replaceAllMapped(
        RegExp(r'_([a-z0-9])'),
        (m) => m[1]!.toUpperCase(),
      );
      expect(i.name, camel, reason: i.fileName);
    }
  });

  test('the Fluent Emoji MIT licence is bundled', () {
    final text = File('assets/icons/hk/LICENSE.txt').readAsStringSync();
    expect(text, contains('MIT License'));
    expect(text, contains('Microsoft'));
  });

  test('docs/icon-brief.md lists every file name', () {
    final brief = File('docs/icon-brief.md').readAsStringSync();
    for (final i in HkIcons.values) {
      expect(brief, contains('`${i.fileName}.svg`'), reason: i.fileName);
    }
  });

  testWidgets('draws the SVG at the given size, never tinted', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Center(child: HkIcon(HkIcons.cashbox, size: 34))),
    );
    final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
    expect(svg.width, 34);
    expect(svg.height, 34);
    expect(svg.colorFilter, isNull);
    expect(tester.getSize(find.byType(SvgPicture)), const Size(34, 34));
  });

  testWidgets('default sizes: 36dp, 96dp for the empty state', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Column(
          children: [HkIcon(HkIcons.buy), HkIcon(HkIcons.emptyState)],
        ),
      ),
    );
    final svgs = tester.widgetList<SvgPicture>(find.byType(SvgPicture));
    expect(svgs.map((s) => s.width), [36, 96]);
  });

  testWidgets('a missing SVG falls back to the Material icon',
      (tester) async {
    // flutter_svg calls errorBuilder when the asset can't be loaded.
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            final icon = const HkIcon(HkIcons.cashbox, size: 30)
                .build(context) as SvgPicture;
            return icon.errorBuilder!(context, Exception('x'), StackTrace.empty);
          },
        ),
      ),
    );
    final icon = tester.widget<Icon>(find.byType(Icon));
    expect(icon.icon, HkIcons.cashbox.fallback);
    expect(icon.size, 30);
  });

  testWidgets('semantic label comes from AppStrings', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HkIcon(HkIcons.cashbox)),
    );
    final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
    expect(svg.semanticsLabel, 'ক্যাশবক্স');
  });

  testWidgets('gallery shows one entry per icon and no fallbacks',
      (tester) async {
    HkIcon.debugSetAssets({for (final i in HkIcons.values) i.assetPath});
    tester.view.physicalSize = const Size(1200, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: HkIconGalleryScreen()));
    await tester.pump();
    await tester.pump();
    for (final i in HkIcons.values) {
      expect(
        find.byKey(ValueKey('hk-gallery-${i.fileName}')),
        findsOneWidget,
        reason: i.fileName,
      );
    }
    expect(find.text('fallback'), findsNothing);
    expect(find.textContaining('52/52 SVG'), findsOneWidget);
  });

  testWidgets('real manifest lists every icon', (tester) async {
    final all = await tester.runAsync(() async {
      await AssetManifest.loadFromAssetBundle(rootBundle); // warm the cache
      for (final i in HkIcons.values) {
        if (!await HkIcon.hasArtwork(i)
            .timeout(const Duration(seconds: 5))) {
          return i.fileName;
        }
      }
      return null;
    });
    expect(all, isNull, reason: 'missing from the asset manifest');
  });
}
