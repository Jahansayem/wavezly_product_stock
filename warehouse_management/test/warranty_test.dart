import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/models/warranty.dart';

Warranty _warranty(DateTime soldAt, WarrantyPeriod period) => Warranty(
      id: 'w1',
      userId: 'u1',
      productName: 'Phone',
      soldAt: soldAt,
      periodMonths: period.months,
      expiresAt: period.expiryFrom(soldAt),
      createdAt: soldAt,
      updatedAt: soldAt,
    );

void main() {
  group('WarrantyPeriod', () {
    test('months per unit', () {
      expect(const WarrantyPeriod(12, WarrantyPeriodUnit.month).months, 12);
      expect(const WarrantyPeriod(2, WarrantyPeriodUnit.year).months, 24);
      expect(const WarrantyPeriod(15, WarrantyPeriodUnit.day).months, 1);
      expect(const WarrantyPeriod(45, WarrantyPeriodUnit.day).months, 2);
    });

    test('expiry by unit', () {
      final start = DateTime(2026, 1, 10);
      expect(const WarrantyPeriod(15, WarrantyPeriodUnit.day).expiryFrom(start),
          DateTime(2026, 1, 25));
      expect(const WarrantyPeriod(6, WarrantyPeriodUnit.month).expiryFrom(start),
          DateTime(2026, 7, 10));
      expect(const WarrantyPeriod(1, WarrantyPeriodUnit.year).expiryFrom(start),
          DateTime(2027, 1, 10));
    });

    test('month end clamps', () {
      expect(
        const WarrantyPeriod(1, WarrantyPeriodUnit.month)
            .expiryFrom(DateTime(2026, 1, 31)),
        DateTime(2026, 2, 28),
      );
    });

    test('empty period is invalid', () {
      expect(const WarrantyPeriod(0, WarrantyPeriodUnit.month).isValid, false);
    });
  });

  group('Warranty buckets', () {
    final sold = DateTime(2026, 1, 1);
    final w = _warranty(sold, const WarrantyPeriod(1, WarrantyPeriodUnit.year));
    // Expires 2027-01-01.

    test('active with more than 30 days left', () {
      final now = DateTime(2026, 6, 1);
      expect(w.bucketAt(now), WarrantyBucket.active);
      expect(w.remainingFractionAt(now), closeTo(0.58, 0.01));
    });

    test('30-day boundary', () {
      expect(w.bucketAt(DateTime(2026, 12, 2)), WarrantyBucket.active);
      expect(w.bucketAt(DateTime(2026, 12, 2, 0, 1)),
          WarrantyBucket.expiringSoon);
      expect(w.daysLeftAt(DateTime(2026, 12, 20)), 12);
    });

    test('expired at and after expiry', () {
      expect(w.bucketAt(DateTime(2027, 1, 1)), WarrantyBucket.expired);
      expect(w.daysLeftAt(DateTime(2027, 2, 1)), 0);
      expect(w.remainingFractionAt(DateTime(2027, 2, 1)), 0);
    });

    test('toMap / fromMap round trip', () {
      final back = Warranty.fromMap(w.toMap());
      expect(back.expiresAt, w.expiresAt);
      expect(back.periodMonths, 12);
      expect(back.status, WarrantyStatus.active);
    });
  });
}
