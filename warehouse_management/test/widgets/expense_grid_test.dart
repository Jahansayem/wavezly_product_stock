import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/models/expense_category.dart';
import 'package:wavezly/screens/expense_management_screen_v3.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/widgets/hk/hk_icon.dart';

void main() {
  test('expense icon mapping', () {
    expect(expenseIconFor('payments'), HkIcons.expenseSalary);
    expect(expenseIconFor('inventory_2'), HkIcons.expensePurchase);
    expect(expenseIconFor('receipt'), HkIcons.expenseBill);
    expect(expenseIconFor('storefront'), HkIcons.expenseRent);
    expect(expenseIconFor('local_shipping'), HkIcons.expenseTransport);
    expect(expenseIconFor('celebration'), HkIcons.expenseDefault);
  });

  test('default categories: বেতন, কেনা, বিল, ভাড়া without ids', () {
    final defaults = defaultExpenseCategories();
    expect(defaults.map((c) => c.nameBengali), ['বেতন', 'কেনা', 'বিল', 'ভাড়া']);
    expect(defaults.map((c) => c.iconName),
        ['payments', 'inventory_2', 'receipt', 'storefront'],);
    expect(defaults.every((c) => c.id == null), isTrue);
  });

  test('saved categories first, then only the missing defaults', () {
    final saved = [
      ExpenseCategory(
        id: 'a',
        name: 'Salary',
        nameBengali: 'বেতন',
        iconName: 'payments',
        iconColor: 'blue600',
        bgColor: 'blue100',
      ),
      ExpenseCategory(
        id: 'b',
        name: 'Tea',
        nameBengali: 'চা',
        iconName: 'restaurant',
        iconColor: 'blue600',
        bgColor: 'blue100',
      ),
    ];
    final merged = withDefaultExpenseCategories(saved);
    expect(merged.map((c) => c.nameBengali), ['বেতন', 'চা', 'কেনা', 'বিল', 'ভাড়া']);
    expect(merged.first.id, 'a');
    expect(withDefaultExpenseCategories([]).length, 4);
  });

  testWidgets('grid: 3 columns, 4th tile wraps, tap passes the category',
      (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    ExpenseCategory? tapped;
    final categories = defaultExpenseCategories();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 395,
            child: ExpenseCategoryGrid(
              categories: categories,
              onTap: (c) => tapped = c,
            ),
          ),
        ),
      ),
    );

    expect(find.byType(HkTile), findsNWidgets(4));
    final first = tester.getTopLeft(find.text('বেতন'));
    final third = tester.getTopLeft(find.text('বিল'));
    final fourth = tester.getTopLeft(find.text('ভাড়া'));
    expect(third.dy, closeTo(first.dy, 0.5));
    expect(fourth.dy, greaterThan(first.dy));

    final tile = tester.getSize(find.byType(HkTile).first);
    expect(tile.height, greaterThanOrEqualTo(48));
    expect(tile.width, greaterThanOrEqualTo(48));

    await tester.tap(find.text('কেনা'));
    expect(tapped?.nameBengali, 'কেনা');
  });
}
