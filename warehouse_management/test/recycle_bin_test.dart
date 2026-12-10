import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/services/soft_delete_service.dart';

RecycleBinItem _deletedDaysAgo(double days) => RecycleBinItem(
      entity: RecycleEntity.sale,
      id: 's1',
      title: 'x',
      deletedAt: DateTime.now()
          .toUtc()
          .subtract(Duration(minutes: (days * 24 * 60).round())),
    );

void main() {
  group('RecycleBinItem.daysLeft', () {
    test('just deleted shows the full 30 days', () {
      expect(_deletedDaysAgo(0).daysLeft, 30);
    });

    test('counts partial days up', () {
      expect(_deletedDaysAgo(1.5).daysLeft, 29);
      expect(_deletedDaysAgo(29.9).daysLeft, 1);
    });

    test('never goes below zero once expired', () {
      expect(_deletedDaysAgo(30).daysLeft, 0);
      expect(_deletedDaysAgo(45).daysLeft, 0);
    });
  });

  group('SoftDeleteService.sameInstant', () {
    test('matches device and Postgres formats of one moment', () {
      expect(
        SoftDeleteService.sameInstant(
          '2026-12-10T08:15:30.123Z',
          '2026-12-10T08:15:30.123+00:00',
        ),
        isTrue,
      );
      expect(
        SoftDeleteService.sameInstant(
          '2026-12-10T08:15:30.123456Z',
          '2026-12-10T14:15:30.123+06:00',
        ),
        isTrue,
      );
    });

    test('keeps separate deletes apart', () {
      expect(
        SoftDeleteService.sameInstant(
          '2026-12-10T08:15:30.000Z',
          '2026-12-10T08:15:35.000Z',
        ),
        isFalse,
      );
    });

    test('null never matches', () {
      expect(SoftDeleteService.sameInstant(null, '2026-12-10T08:15:30Z'),
          isFalse);
      expect(SoftDeleteService.sameInstant(null, null), isFalse);
    });
  });
}
