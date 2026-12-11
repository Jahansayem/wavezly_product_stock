import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/features/tour/practice_mode.dart';
import 'package:wavezly/features/tour/tour_controller.dart';
import 'package:wavezly/features/tour/tour_layer.dart';
import 'package:wavezly/features/tour/tour_step.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/customer.dart';
import 'package:wavezly/models/customer_transaction.dart';
import 'package:wavezly/models/product.dart';
import 'package:wavezly/screens/dynamic_due_details_screen.dart';
import 'package:wavezly/screens/give_due_screen.dart';
import 'package:wavezly/screens/product_list_screen.dart';
import 'package:wavezly/services/customer_service.dart';
import 'package:wavezly/services/product_service.dart';
import 'package:wavezly/widgets/hk/hk_icons.dart';
import 'package:wavezly/widgets/product_form_body.dart';

/// Records every call; reads answer with empty data, and anything else
/// counts as a write (which practice mode must never make).
mixin _Recorder {
  final List<String> writes = [];

  static const _reads = {
    'getAllProductsLocalOnly',
    'getAllProducts',
    'getCustomerTransactions',
    'getCustomerById',
    'getAllCustomers',
  };

  Object? record(Invocation i) {
    final name = i.memberName.toString().split('"')[1];
    if (_reads.contains(name)) return null;
    writes.add(name);
    throw TestFailure('practice mode called the write $name');
  }
}

class _FakeProductService with _Recorder implements ProductService {
  @override
  Stream<List<Product>> getAllProductsLocalOnly() => Stream.value(const []);

  @override
  dynamic noSuchMethod(Invocation i) => record(i);
}

class _FakeCustomerService with _Recorder implements CustomerService {
  @override
  Stream<List<CustomerTransaction>> getCustomerTransactions(
    String customerId,
  ) =>
      Stream.value(const []);

  @override
  Future<Customer?> getCustomerById(String id) async => null;

  @override
  dynamic noSuchMethod(Invocation i) => record(i);
}

TourDefinition _practiceTour(String targetId) => TourDefinition(
      id: 'practice',
      icon: HkIcons.sell,
      title: 't',
      description: 'd',
      startLabel: 's',
      steps: [TourStep(targetId: targetId, text: 'x')],
    );

ProductFormResult _formResult() => ProductFormResult(
      name: 'চা পাতা',
      salePrice: 120,
      stockQty: 10,
      purchasePrice: 100,
      unit: 'pcs',
      sellOnline: false,
      wholesaleEnabled: false,
      stockAlertEnabled: false,
      vatEnabled: false,
      warrantyEnabled: false,
      discountEnabled: false,
      imagePaths: const [],
    );

/// Pumps route transitions through (pumpAndSettle never settles here: the
/// due screen shows a progress spinner while its fake stream is empty).
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  final c = TourController.instance;
  late List<String> practiceResults;

  setUp(() {
    practiceResults = [];
    c.showPracticeResult = (message, _) async => practiceResults.add(message);
  });
  tearDown(() {
    c.reset();
    PracticeMode.active = false;
  });

  Future<void> pumpApp(WidgetTester tester, Widget home) async {
    // Wide enough for the test font (wider glyphs than the app's).
    tester.view.physicalSize = const Size(700, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppStrings.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('bn')],
        locale: const Locale('bn'),
        builder: (context, child) => TourHost(child: child!),
        home: home,
      ),
    );
    await tester.pump();
  }

  group('practice tours save nothing', () {
    testWidgets('পণ্য যোগ: the saved form adds no product', (tester) async {
      final products = _FakeProductService();
      await pumpApp(tester, ProductListScreen(productService: products));
      c.start(_practiceTour(TourIds.productAdd));
      await tester.pump();

      // What the add button runs with the form's saved result.
      final state = tester.state(find.byType(ProductListScreen));
      await (state as dynamic).handleAddResultForTest(_formResult());
      await tester.pumpAndSettle();

      expect(products.writes, isEmpty);
      expect(practiceResults, ['প্রোডাক্ট যোগ করা হয়েছে (অনুশীলন)']);
      expect(c.isActive, isFalse, reason: 'the tour ends after its result');
    });

    testWidgets('বাকির খাতা: the given due adds no transaction', (tester) async {
      final customers = _FakeCustomerService();
      await pumpApp(
        tester,
        DynamicDueDetailsScreen(
          customer: Customer(id: TourIds.practiceSampleId, name: 'রহিম স্টোর'),
          customerService: customers,
        ),
      );
      c.start(_practiceTour(TourIds.dueGive));
      await tester.pump();

      // Press GIVE (the tour's own tap handling is covered in
      // tour_overlay_test.dart).
      tester
          .widget<GestureDetector>(
            find
                .ancestor(
                  of: find.text('GIVE (দিচ্ছি)'),
                  matching: find.byType(GestureDetector),
                )
                .first,
          )
          .onTap!();
      await _settle(tester);
      expect(find.byType(GiveDueScreen), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '500');
      await tester.pump();
      await tester.tap(find.text('আপডেট'));
      await _settle(tester);

      expect(customers.writes, isEmpty);
      expect(practiceResults, ['বাকি যোগ করা হয়েছে (অনুশীলন)']);
    });
  });

  test('backstop: a missed call site fails instead of saving', () {
    PracticeMode.active = true;
    expect(
      () => PracticeMode.ensureCanWrite('addProduct'),
      throwsA(isA<PracticeModeWriteBlocked>()),
    );
    PracticeMode.active = false;
    expect(() => PracticeMode.ensureCanWrite('addProduct'), returnsNormally);
  });

  test('backstop is wired into every write the tours can reach', () {
    // Each write entry point checks PracticeMode before touching the
    // database or the sync queue.
    const expected = {
      'lib/repositories/product_repository.dart': [
        'addProduct',
        'addProductGroup',
        'applyLocalStockDeductions',
      ],
      'lib/repositories/sales_repository.dart': [
        'processSale',
        'processQuickCashSale',
      ],
      'lib/repositories/customer_repository.dart': [
        'createCustomer',
        'addTransaction',
      ],
      'lib/sync/sync_service.dart': ['queueOperation'],
    };
    for (final entry in expected.entries) {
      final source = File(entry.key).readAsStringSync();
      for (final method in entry.value) {
        expect(
          source.contains("PracticeMode.ensureCanWrite('$method')"),
          isTrue,
          reason: '${entry.key} $method',
        );
      }
    }
  });
}
