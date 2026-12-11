import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/subscription_purchase.dart';
import 'package:wavezly/screens/subscription_payment_screen.dart';
import 'package:wavezly/screens/subscription_screen.dart';
import 'package:wavezly/services/subscription_purchase_service.dart';

// Widget tests resolve to the default en_US locale.
final _s = AppStrings(const Locale('en'));

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('nothing is preselected; tapping a plan enables the button',
      (tester) async {
    _phone(tester);
    final gateway = _FakeGateway(catalog: _catalog());

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [AppStrings.delegate],
        home: SubscriptionScreen(gateway: gateway, autoPlayBanner: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('স্পেশাল অফার'), findsOneWidget);
    expect(find.text(_s.subLimitedTime), findsOneWidget);
    FilledButton button() =>
        tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button().onPressed, isNull);

    await tester.tap(find.text('স্পেশাল অফার'));
    await tester.pump();
    expect(button().onPressed, isNotNull);

    await tester.tap(find.text(_s.subInvest));
    await tester.pumpAndSettle();

    expect(find.byType(SubscriptionPaymentScreen), findsOneWidget);
  });

  testWidgets('pending payment disables creating another request',
      (tester) async {
    _phone(tester);
    final gateway = _FakeGateway(catalog: _catalog(hasPending: true));

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [AppStrings.delegate],
        home: SubscriptionScreen(gateway: gateway, autoPlayBanner: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(_s.subPendingTitle), findsOneWidget);
    await tester.tap(find.text('স্পেশাল অফার'));
    await tester.pump();
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
  });

  testWidgets('payment form submits selected channel and transaction id',
      (tester) async {
    _phone(tester);
    final gateway = _FakeGateway(catalog: _catalog());

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SubscriptionPaymentScreen(
                  plan: _catalog().plans.first,
                  channels: _catalog().channels,
                  gateway: gateway,
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'TXN-10009');
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();

    expect(gateway.submittedTransactionId, 'TXN-10009');
    expect(find.text('open'), findsOneWidget);
  });
}

/// A 411x914dp phone, so the whole plan list is built.
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}

SubscriptionCatalog _catalog({bool hasPending = false}) {
  return SubscriptionCatalog(
    plans: const [
      SubscriptionPlan(
        id: 'plan-1',
        code: 'special_lifetime',
        titleBn: 'স্পেশাল অফার',
        descriptionBn: 'আজীবন সাবস্ক্রিপশন!',
        priceBdt: 6000,
        originalPriceBdt: 10000,
        badgeBn: '৪০% ছাড়',
        isFeatured: true,
        isLifetime: true,
      ),
    ],
    channels: const [
      SubscriptionPaymentChannel(
        id: 'channel-1',
        method: 'bkash',
        labelBn: 'বিকাশ',
        accountNumber: '01700000000',
      ),
    ],
    pendingRequest: hasPending
        ? SubscriptionPaymentRequest(
            id: 'request-1',
            planTitleBn: 'স্পেশাল অফার',
            amountBdt: 6000,
            status: 'pending',
            transactionId: 'TXN-OLD',
            createdAt: DateTime(2026, 5, 25),
          )
        : null,
  );
}

class _FakeGateway implements SubscriptionPurchaseGateway {
  _FakeGateway({required this.catalog});

  final SubscriptionCatalog catalog;
  String? submittedTransactionId;

  @override
  Future<SubscriptionCatalog> loadCatalog() async => catalog;

  @override
  Future<SubscriptionPaymentRequest> submitRequest({
    required SubscriptionPlan plan,
    required SubscriptionPaymentChannel channel,
    required String transactionId,
  }) async {
    submittedTransactionId = transactionId;
    return SubscriptionPaymentRequest(
      id: 'new-request',
      planTitleBn: plan.titleBn,
      amountBdt: plan.priceBdt,
      status: 'pending',
      transactionId: transactionId,
      createdAt: DateTime(2026, 5, 25),
    );
  }
}
