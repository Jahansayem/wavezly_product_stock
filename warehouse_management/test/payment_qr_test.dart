import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/models/payment_qr.dart';

void main() {
  group('PaymentQr', () {
    final created = DateTime.utc(2026, 12, 10, 8);
    final qr = PaymentQr(
      id: 'a1',
      userId: 'u1',
      provider: PaymentProvider.rocket,
      accountType: PaymentAccountType.merchant,
      accountNumber: '017112345678',
      accountName: 'রহমান স্টোর',
      qrImageUrl: 'https://x/payment-qr/u1/qr_1.png',
      printOnReceipt: true,
      createdAt: created,
      updatedAt: created,
    );

    test('toMap / fromMap round-trips, with SQLite 0/1 flags too', () {
      final map = qr.toMap();
      expect(map['provider'], 'rocket');
      expect(map['print_on_receipt'], true);
      expect(map['show_online'], false);

      final back = PaymentQr.fromMap(map);
      expect(back.provider, PaymentProvider.rocket);
      expect(back.accountType, PaymentAccountType.merchant);
      expect(back.accountNumber, '017112345678');
      expect(back.accountName, 'রহমান স্টোর');
      expect(back.qrImageUrl, qr.qrImageUrl);
      expect(back.printOnReceipt, isTrue);
      expect(back.showOnline, isFalse);
      expect(back.createdAt.toUtc(), created);

      final sqlite = Map<String, dynamic>.from(map)
        ..['print_on_receipt'] = 1
        ..['show_online'] = 0
        ..['qr_image_url'] = '';
      final fromDb = PaymentQr.fromMap(sqlite);
      expect(fromDb.printOnReceipt, isTrue);
      expect(fromDb.hasUploadedImage, isFalse);
    });

    test('copyWith can clear the uploaded image', () {
      expect(qr.copyWith(clearQrImage: true).qrImageUrl, isNull);
      expect(qr.copyWith(showOnline: true).qrImageUrl, qr.qrImageUrl);
    });

    test('normalizeNumber validates per provider', () {
      expect(PaymentQr.normalizeNumber('০১৭১১-২৩৪৫৬৭', PaymentProvider.bkash),
          '01711234567');
      expect(PaymentQr.normalizeNumber('+8801711234567', PaymentProvider.nagad),
          '01711234567');
      expect(
          PaymentQr.normalizeNumber('017112345678', PaymentProvider.bkash), isNull);
      expect(PaymentQr.normalizeNumber('017112345678', PaymentProvider.rocket),
          '017112345678');
      expect(PaymentQr.normalizeNumber('01711234567', PaymentProvider.rocket),
          '01711234567');
      expect(PaymentQr.normalizeNumber('0171123', PaymentProvider.rocket), isNull);
    });

    test('formatNumber splits after the prefix', () {
      expect(PaymentQr.formatNumber('01711234567'), '01711-234567');
    });
  });
}
