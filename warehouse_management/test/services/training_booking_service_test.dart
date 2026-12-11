import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wavezly/services/training_booking_service.dart';

const _shop = '11111111-2222-4333-8444-555555555555';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  TrainingBookingService service({
    bool online = true,
    Future<bool> Function()? fetchHasOpen,
    Future<void> Function(Map<String, dynamic>)? insert,
  }) =>
      TrainingBookingService(
        isOnline: () async => online,
        fetchHasOpen: fetchHasOpen ?? () async => false,
        insert: insert ?? (_) async {},
        userPhone: () async => '+8801700000000',
        userId: () => 'user-1',
        shopId: () => _shop,
      );

  test('book inserts one requested row and remembers it', () async {
    final rows = <Map<String, dynamic>>[];
    final s = service(insert: (r) async => rows.add(r));
    expect(await s.book(phone: '+8801700000000'), TrainingBookingOutcome.booked);
    expect(rows, [
      {
        'user_id': 'user-1',
        'shop_id': _shop,
        'phone': '+8801700000000',
        'status': 'requested',
      },
    ]);
    // Reopened offline: still shown as booked.
    final offline = service(fetchHasOpen: () async => throw Exception('net'));
    expect(await offline.hasOpenBooking(), isTrue);
  });

  test('an existing open booking (unique index) counts as booked', () async {
    final s = service(
      insert: (_) async =>
          throw Exception('duplicate key value violates unique constraint (23505)'),
    );
    expect(await s.book(), TrainingBookingOutcome.alreadyBooked);
  });

  test('offline sends nothing', () async {
    var inserts = 0;
    final s = service(online: false, insert: (_) async => inserts++);
    expect(await s.book(), TrainingBookingOutcome.offline);
    expect(inserts, 0);
  });

  test('other errors fail and leave the button enabled', () async {
    final s = service(insert: (_) async => throw Exception('relation does not exist'));
    expect(await s.book(), TrainingBookingOutcome.failed);
    expect(await service().hasOpenBooking(), isFalse);
  });

  test('hasOpenBooking reads the server', () async {
    expect(await service(fetchHasOpen: () async => true).hasOpenBooking(), isTrue);
    expect(await service().hasOpenBooking(), isFalse);
  });

  test('phone numbers are shown as +880…', () {
    expect(TrainingBookingService.normalizePhone('8801724879113'),
        '+8801724879113',);
    expect(TrainingBookingService.normalizePhone('01724879113'),
        '+8801724879113',);
    expect(TrainingBookingService.normalizePhone('+880 1724-879113'),
        '+8801724879113',);
    expect(TrainingBookingService.normalizePhone('  '), isNull);
  });
}
