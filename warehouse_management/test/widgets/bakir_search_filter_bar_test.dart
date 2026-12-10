import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/widgets/bakir_khata/bakir_search_filter_bar.dart';

void main() {
  testWidgets('search row: hint, inline filter and sort callbacks',
      (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    var filters = 0;
    var sorts = 0;
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BakirSearchFilterBar(
            searchController: controller,
            onFilterTap: () => filters++,
            onSortTap: () => sorts++,
            onSearchChanged: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('খুঁজুন (নাম,মোবাইল)'), findsOneWidget);

    await tester.tap(find.text('ফিল্টার'));
    expect(filters, 1);

    await tester.tap(find.byTooltip('সাজান'));
    expect(sorts, 1);

    final sortSize = tester.getSize(find.byTooltip('সাজান'));
    expect(sortSize.width, greaterThanOrEqualTo(48));
    expect(sortSize.height, greaterThanOrEqualTo(48));
  });
}
