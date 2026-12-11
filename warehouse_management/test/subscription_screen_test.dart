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
  _genericTest();
  _epsTests();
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
    expect(find.text(_s.subPayTitle), findsOneWidget);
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
        localizationsDelegates: const [AppStrings.delegate],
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

    expect(find.text(_s.subPayTitle), findsOneWidget);
    await tester.tap(find.text('বিকাশ'));
    await tester.pumpAndSettle();
    expect(find.text(_s.subPaySendMoneyTo('01700000000')), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'TXN-10009');
    await tester.tap(find.text(_s.subPaySubmit));
    await tester.pumpAndSettle();

    expect(gateway.submittedTransactionId, 'TXN-10009');
    expect(find.text('open'), findsOneWidget);
  });
}

void _genericTest() {
  testWidgets('generic payment (SMS pack) shows its own footnote and submits',
      (tester) async {
    _phone(tester);
    String? sent;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [AppStrings.delegate],
        home: SubscriptionPaymentScreen.generic(
          item:
              const PurchasableItem(id: 'p', titleBn: 'SMS 500', priceBdt: 250),
          channels: _catalog().channels,
          footnote: 'SMS credits are added after approval.',
          onSubmit: (channel, trxId) async => sent = '${channel.id}/$trxId',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('বিকাশ'));
    await tester.pumpAndSettle();
    expect(find.text('SMS credits are added after approval.'), findsOneWidget);

    await tester.tap(find.text(_s.subPaySubmit));
    await tester.pump();
    expect(find.text(_s.subPayNeedTrx), findsOneWidget);
    expect(sent, isNull);

    await tester.enterText(find.byType(TextField), 'ABC123');
    await tester.tap(find.text(_s.subPaySubmit));
    await tester.pumpAndSettle();
    expect(sent, 'channel-1/ABC123');
  });
}

class _EpsGateway extends _FakeGateway implements EpsCheckoutGateway {
  _EpsGateway() : super(catalog: _catalog());

  String status = 'pending';
  int checks = 0;

  @override
  Future<EpsCheckoutStart> startEpsCheckout(SubscriptionPlan plan) async =>
      EpsCheckoutStart(
        redirectUrl: Uri.parse('https://sandbox.example/pay?id=1'),
        merchantTransactionId: '17650000000001',
      );

  @override
  Future<String> epsCheckoutStatus(String id) async {
    checks++;
    return status;
  }
}

const _epsChannel = SubscriptionPaymentChannel(
  id: 'eps-1',
  method: 'eps',
  labelBn: 'কার্ড / মোবাইল ব্যাংকিং',
  accountNumber: 'EPS',
);

void _epsTests() {
  testWidgets('EPS: opens the gateway page, checks, pops on success',
      (tester) async {
    _phone(tester);
    final gateway = _EpsGateway();
    final opened = <Uri>[];
    bool? popped;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [AppStrings.delegate],
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              popped = await Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (_) => SubscriptionPaymentScreen(
                    plan: _catalog().plans.first,
                    channels: [_epsChannel, ..._catalog().channels],
                    gateway: gateway,
                    openUrl: (url) async {
                      opened.add(url);
                      return true;
                    },
                  ),
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text(_s.subEpsTitle), findsOneWidget);

    await tester.tap(find.text('কার্ড / মোবাইল ব্যাংকিং'));
    await tester.pumpAndSettle();
    expect(opened.single.host, 'sandbox.example');

    await tester.tap(find.text(_s.subEpsCheck));
    await tester.pumpAndSettle();
    expect(find.text(_s.subEpsStillPending), findsOneWidget);

    gateway.status = 'approved';
    await tester.tap(find.text(_s.subEpsCheck));
    await tester.pumpAndSettle();
    expect(popped, isTrue);
    expect(gateway.checks, 2);
  });

  testWidgets('EPS tile is hidden for the SMS pack', (tester) async {
    _phone(tester);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [AppStrings.delegate],
        home: SubscriptionPaymentScreen.generic(
          item:
              const PurchasableItem(id: 'p', titleBn: 'SMS 500', priceBdt: 250),
          channels: [_epsChannel, ..._catalog().channels],
          footnote: 'x',
          onSubmit: (_, __) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(_s.subEpsTitle), findsNothing);
    expect(find.text('বিকাশ'), findsOneWidget);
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
