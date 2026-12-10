import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/product.dart';
import 'package:wavezly/screens/stock_book_screen_v2.dart';
import 'package:wavezly/utils/number_formatter.dart';

Future<void> _pumpTile(WidgetTester tester, Product product) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('bn'),
      supportedLocales: const [Locale('bn'), Locale('en')],
      localizationsDelegates: const [
        AppStrings.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: ProductStockTile(product: product)),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('stock value is quantity × buy price and rows sum to the total', () {
    final products = [
      Product(name: 'a', quantity: 20, cost: 70),
      Product(name: 'b', quantity: 3, cost: 12.5),
      Product(name: 'c', quantity: 0, cost: 99),
      Product(name: 'd', quantity: 4),
    ];
    expect(stockValue(products[0]), 1400);
    expect(stockValue(products[1]), 37.5);
    expect(stockValue(products[2]), 0);
    expect(stockValue(products[3]), 0);
    final total = products.fold<double>(0, (s, p) => s + stockValue(p));
    expect(total, 1437.5);
  });

  testWidgets('row shows stock value, not unit price', (tester) async {
    await _pumpTile(tester, Product(name: 'টেস্ট', quantity: 20, cost: 70));
    expect(find.text(formatTaka(1400)), findsOneWidget);
    expect(find.text(formatTaka(70)), findsNothing);
    expect(find.text('কম স্টক'), findsNothing);
    expect(find.text('স্টক শেষ'), findsNothing);
  });

  testWidgets('low and out-of-stock rows get a red pill', (tester) async {
    await _pumpTile(
      tester,
      Product(
        name: 'low',
        quantity: 2,
        cost: 10,
        stockAlertEnabled: true,
        minStockLevel: 5,
      ),
    );
    expect(find.text('কম স্টক'), findsOneWidget);

    await _pumpTile(tester, Product(name: 'out', quantity: 0, cost: 10));
    expect(find.text('স্টক শেষ'), findsOneWidget);
  });
}
