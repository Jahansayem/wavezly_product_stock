import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/screens/settings/payment_qr_screen.dart';
import 'package:wavezly/services/app_lock_service.dart';
import 'package:wavezly/services/app_reset_service.dart';
import 'package:wavezly/services/business_profile_service.dart';
import 'package:wavezly/services/currency_settings.dart';
import 'package:wavezly/services/data_export_service.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/utils/security_helpers.dart';

void main() {
  // F2: amounts show one way everywhere (formatTaka). The দশমিক পয়েন্ট
  // setting no longer changes them; the old helper is a wrapper.
  group('NumberFormatter.formatCurrency (deprecated) = formatTaka', () {
    tearDown(() => CurrencySettings.decimals.value = 2);

    test('ignores explicit decimals', () {
      // ignore: deprecated_member_use_from_same_package
      expect(NumberFormatter.formatCurrency(1234.56, decimals: 0), '১,২৩৪.৫৬ ৳');
      // ignore: deprecated_member_use_from_same_package
      expect(NumberFormatter.formatCurrency(1000, decimals: 2), '১,০০০ ৳');
    });

    test('ignores the saved setting', () {
      CurrencySettings.decimals.value = 0;
      // ignore: deprecated_member_use_from_same_package
      expect(NumberFormatter.formatCurrency(1234567.4), '১২,৩৪,৫৬৭.৪০ ৳');
      CurrencySettings.decimals.value = 1;
      // ignore: deprecated_member_use_from_same_package
      expect(NumberFormatter.formatCurrency(5), '৫ ৳');
    });

    test('grouping and negatives', () {
      // ignore: deprecated_member_use_from_same_package
      expect(NumberFormatter.formatCurrency(0), '০ ৳');
      // ignore: deprecated_member_use_from_same_package
      expect(NumberFormatter.formatCurrency(-1234.5), '-১,২৩৪.৫০ ৳');
    });
  });

  group('AppLockService.shouldLockOnResume', () {
    final now = DateTime(2026, 12, 10, 12);

    bool decide({
      bool enabled = true,
      bool loggedIn = true,
      bool shell = true,
      bool suppressed = false,
      Duration away = const Duration(minutes: 1),
    }) =>
        AppLockService.shouldLockOnResume(
          enabled: enabled,
          loggedIn: loggedIn,
          mainShellActive: shell,
          suppressed: suppressed,
          pausedAt: now.subtract(away),
          now: now,
        );

    test('locks after the grace period', () {
      expect(decide(), isTrue);
      expect(decide(away: AppLockService.lockGracePeriod), isTrue);
    });

    test('does not lock for a short switch away', () {
      expect(decide(away: const Duration(seconds: 5)), isFalse);
    });

    test('does not lock when disabled, logged out, before the shell, or '
        'while a share sheet is open', () {
      expect(decide(enabled: false), isFalse);
      expect(decide(loggedIn: false), isFalse);
      expect(decide(shell: false), isFalse);
      expect(decide(suppressed: true), isFalse);
    });

    test('PIN hash check used by the lock screen', () {
      final hash = SecurityHelpers.hashPin('12345');
      expect(SecurityHelpers.verifyPin('12345', hash), isTrue);
      expect(SecurityHelpers.verifyPin('54321', hash), isFalse);
    });
  });

  group('BusinessProfileService.databaseFileFor', () {
    test('primary or unknown shop keeps the legacy file', () {
      expect(
        BusinessProfileService.databaseFileFor(
            businessId: null, primaryBusinessId: null),
        'wavezly.db',
      );
      expect(
        BusinessProfileService.databaseFileFor(
            businessId: 'a', primaryBusinessId: 'a'),
        'wavezly.db',
      );
    });

    test('other shops get their own file', () {
      expect(
        BusinessProfileService.databaseFileFor(
          businessId: '6f1c-22ab',
          primaryBusinessId: 'a',
        ),
        'wavezly_6f1c-22ab.db',
      );
      expect(
        BusinessProfileService.databaseFileFor(
          businessId: '../x',
          primaryBusinessId: 'a',
        ),
        'wavezly_x.db',
      );
    });
  });

  group('AppResetService.isConfirmationValid', () {
    test('accepts RESET or রিসেট only', () {
      expect(AppResetService.isConfirmationValid('RESET'), isTrue);
      expect(AppResetService.isConfirmationValid(' reset '), isTrue);
      expect(AppResetService.isConfirmationValid('রিসেট'), isTrue);
      expect(AppResetService.isConfirmationValid('RESE'), isFalse);
      expect(AppResetService.isConfirmationValid(''), isFalse);
    });
  });

  group('PaymentQrScreen.normalizeNumber', () {
    test('normalizes valid numbers', () {
      expect(PaymentQrScreen.normalizeNumber('01712345678'), '01712345678');
      expect(PaymentQrScreen.normalizeNumber('+880 1712-345678'), '01712345678');
      expect(PaymentQrScreen.normalizeNumber('০১৭১২৩৪৫৬৭৮'), '01712345678');
    });

    test('rejects invalid numbers', () {
      expect(PaymentQrScreen.normalizeNumber('0171234567'), isNull);
      expect(PaymentQrScreen.normalizeNumber('01212345678'), isNull);
      expect(PaymentQrScreen.normalizeNumber('abc'), isNull);
    });
  });

  group('DataExportService.buildWorkbook', () {
    test('one sheet per table with a header row and no sync columns', () {
      final excel = DataExportService.buildWorkbook({
        'products': [
          {'id': 'p1', 'name': 'চাল', 'quantity': 5, 'cost': 60.5, 'is_synced': 1},
          {'id': 'p2', 'name': 'ডাল', 'quantity': 2, 'cost': 110.0, 'is_synced': 0},
        ],
        'customers': [],
      });

      expect(excel.tables.keys, containsAll(['products', 'customers']));
      expect(excel.tables.keys, isNot(contains('Sheet1')));

      final products = excel.tables['products']!;
      expect(products.maxRows, 3);
      final header = products.rows.first
          .map((cell) => (cell?.value as TextCellValue?)?.value.text)
          .toList();
      expect(header, ['id', 'name', 'quantity', 'cost']);
      expect(products.rows[1][2]?.value, isA<IntCellValue>());
      expect(products.rows[1][3]?.value, isA<DoubleCellValue>());

      expect(excel.encode(), isNotNull);
    });
  });
}
