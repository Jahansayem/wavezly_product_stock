import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/utils/due_totals.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/utils/profile_display.dart';
import 'package:wavezly/widgets/bakir_khata/bakir_summary_card.dart';

void main() {
  group('computeDueTotals', () {
    test('customer owes 5000 → পাবো 5000, net পাবো', () {
      final t = computeDueTotals([5000]);
      expect(t.toReceive, 5000);
      expect(t.toGive, 0);
      expect(t.net, 5000);
      expect(t.toMap()['netTotal'], 5000);
    });

    test('mixed balances net out; zero is ignored', () {
      final t = computeDueTotals([5000, -1200, 0]);
      expect(t.toReceive, 5000);
      expect(t.toGive, 1200);
      expect(t.net, 3800);
    });

    test('shop owes customer → net দিবো (negative)', () {
      expect(computeDueTotals([-700]).net, -700);
    });
  });

  group('formatTaka', () {
    test('Bengali digits, BD grouping, decimals only if fractional, ৳ after', () {
      expect(formatTaka(5000), '৫,০০০ ৳');
      expect(formatTaka(1400.4), '১,৪০০.৪০ ৳');
      expect(formatTaka(0), '০ ৳');
      expect(formatTaka(-50), '-৫০ ৳');
      expect(formatTaka(1234567), '১২,৩৪,৫৬৭ ৳');
    });
  });

  group('profile display', () {
    test('synthetic login is never the name', () {
      expect(
        profileDisplayName(
          ownerName: 'phone-8801724879113@halkhata.app',
          shopName: 'মদিনা স্টোর',
        ),
        'মদিনা স্টোর',
      );
      expect(
        profileDisplayName(ownerName: 'phone-8801724879113@halkhata.app'),
        isNull,
      );
      expect(profileDisplayName(ownerName: 'করিম', shopName: 'দোকান'), 'করিম');
    });

    test('phone shown as +880, from phone or synthetic email', () {
      expect(profileDisplayPhone(phone: '01724879113'), '+880 1724-879113');
      expect(profileDisplayPhone(phone: '+8801724879113'), '+880 1724-879113');
      expect(
        profileDisplayPhone(email: 'phone-8801724879113@halkhata.app'),
        '+880 1724-879113',
      );
      expect(profileDisplayPhone(), isNull);
    });
  });

  testWidgets('BakirSummaryCard says সর্বমোট পাবো when customer owes 5000',
      (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    final t = computeDueTotals([5000]);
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
        home: Scaffold(
          body: BakirSummaryCard(
            toReceive: t.toReceive,
            toGive: t.toGive,
            netTotal: t.net,
            onHistoryTap: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    // The amount uses a non-breaking space so ৳ never wraps to its own line.
    expect(find.textContaining('সর্বমোট পাবো: ৫,০০০\u00A0৳'), findsOneWidget);
    expect(find.textContaining('সর্বমোট দিবো'), findsNothing);
  });

  Future<void> pumpCard(WidgetTester tester, List<double> balances) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    final t = computeDueTotals(balances);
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
        home: Scaffold(
          body: BakirSummaryCard(
            toReceive: t.toReceive,
            toGive: t.toGive,
            netTotal: t.net,
            onHistoryTap: () {},
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('shop owes 700 → দিবো card ৭০০ and sentence says দিবো',
      (tester) async {
    await pumpCard(tester, [-700]);
    expect(find.text('৭০০ ৳'), findsOneWidget); // দিবো card
    expect(find.textContaining('সর্বমোট দিবো: ৭০০\u00A0৳'), findsOneWidget);
    expect(find.textContaining('সর্বমোট পাবো'), findsNothing);
  });

  testWidgets('mixed: cards ৫,০০০ / ৮০ and sentence nets পাবো ৪,৯২০',
      (tester) async {
    await pumpCard(tester, [5000, -80, 0]);
    expect(find.text('৫,০০০ ৳'), findsOneWidget);
    expect(find.text('৮০ ৳'), findsOneWidget);
    expect(find.textContaining('সর্বমোট পাবো: ৪,৯২০\u00A0৳'), findsOneWidget);
  });
}
