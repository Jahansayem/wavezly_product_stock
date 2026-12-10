import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/utils/date_formatter.dart';
import 'package:wavezly/widgets/hk/hk_period_chips.dart';

void main() {
  group('DateFormatter.ledgerRange', () {
    test('2-digit Bengali day and year on both sides', () {
      expect(
        DateFormatter.ledgerRange(
            DateTime(2026, 12, 1), DateTime(2026, 12, 31, 23, 59, 59)),
        '০১ ডিসেম্বর, ২৬ - ৩১ ডিসেম্বর, ২৬',
      );
      expect(
        DateFormatter.ledgerRange(DateTime(2026, 1, 1), DateTime(2026, 12, 31)),
        '০১ জানুয়ারী, ২৬ - ৩১ ডিসেম্বর, ২৬',
      );
    });
  });

  group('HkPeriodRange', () {
    final now = DateTime(2026, 12, 11, 15, 30);

    test('current bounds', () {
      final day = HkPeriodRange.current(HkPeriod.day, now);
      expect(day.start, DateTime(2026, 12, 11));
      expect(day.end, DateTime(2026, 12, 11, 23, 59, 59));
      final month = HkPeriodRange.current(HkPeriod.month, now);
      expect(month.start, DateTime(2026, 12, 1));
      expect(month.end, DateTime(2026, 12, 31, 23, 59, 59));
      final year = HkPeriodRange.current(HkPeriod.year, now);
      expect(year.start, DateTime(2026, 1, 1));
      expect(year.end, DateTime(2026, 12, 31, 23, 59, 59));
    });

    test('all-time is unbounded', () {
      final all = HkPeriodRange.current(HkPeriod.allTime, now);
      expect(all.start, isNull);
      expect(all.end, isNull);
      expect(HkPeriodRange.canStep(HkPeriod.allTime), isFalse);
      expect(HkPeriodRange.canStep(HkPeriod.custom), isFalse);
    });

    test('month steps roll over the year', () {
      final next = HkPeriodRange.step(HkPeriod.month, DateTime(2026, 12, 1), 1);
      expect(next.start, DateTime(2027, 1, 1));
      expect(next.end, DateTime(2027, 1, 31, 23, 59, 59));
      final prev = HkPeriodRange.step(HkPeriod.month, DateTime(2026, 1, 1), -1);
      expect(prev.start, DateTime(2025, 12, 1));
      expect(prev.end, DateTime(2025, 12, 31, 23, 59, 59));
      final feb = HkPeriodRange.step(HkPeriod.month, DateTime(2026, 3, 1), -1);
      expect(feb.end, DateTime(2026, 2, 28, 23, 59, 59));
    });

    test('day and year steps', () {
      final day = HkPeriodRange.step(HkPeriod.day, DateTime(2026, 3, 1), -1);
      expect(day.start, DateTime(2026, 2, 28));
      final year = HkPeriodRange.step(HkPeriod.year, DateTime(2026, 1, 1), -1);
      expect(year.start, DateTime(2025, 1, 1));
      expect(year.end, DateTime(2025, 12, 31, 23, 59, 59));
    });

    test('contains', () {
      final y = HkPeriodRange.current(HkPeriod.year, now);
      expect(HkPeriodRange.contains(y.start, y.end, now), isTrue);
      final last = HkPeriodRange.step(HkPeriod.year, y.start!, -1);
      expect(HkPeriodRange.contains(last.start, last.end, now), isFalse);
      expect(HkPeriodRange.contains(null, null, now), isTrue);
    });
  });
}
