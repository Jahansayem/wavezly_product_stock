import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wavezly/services/training_booking_service.dart';

const _shop = '11111111-2222-4333-8444-555555555555';

Map<String, dynamic> _slotRow({
  String id = 'slot-1',
  String date = '2026-12-15',
  String start = '15:00:00',
  String end = '17:00:00',
  int capacity = 3,
  int booked = 1,
}) =>
    {
      'slot_id': id,
      'slot_date': date,
      'start_time': start,
      'end_time': end,
      'capacity': capacity,
      'booked': booked,
    };

const _openRow = {
  'id': 'b-1',
  'status': 'requested',
  'slot_date': '2026-12-15',
  'slot_start': '15:00:00',
  'slot_end': '17:00:00',
  'scheduled_at': null,
  'phone': '+8801700000000',
};

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  TrainingBookingService service({
    bool online = true,
    Future<Map<String, dynamic>?> Function()? fetchOpen,
    Future<bool> Function()? fetchEver,
    Future<void> Function(Map<String, dynamic>)? book,
    Future<void> Function()? cancel,
    List<Map<String, dynamic>>? slots,
  }) =>
      TrainingBookingService(
        isOnline: () async => online,
        fetchAvailability: (_) async => slots ?? [_slotRow()],
        fetchOpenBooking: fetchOpen ?? () async => null,
        fetchEverBooked: fetchEver ?? () async => false,
        bookRpc: book ?? (_) async {},
        cancelRpc: cancel ?? () async {},
        userPhone: () async => '+8801700000000',
        userId: () => 'user-1',
        shopId: () => _shop,
      );

  test('availability parses slots and free places', () async {
    final slots = await service(
      slots: [_slotRow(), _slotRow(id: 'slot-2', booked: 3)],
    ).availability();
    expect(slots, hasLength(2));
    expect(slots![0].startMinutes, 15 * 60);
    expect(slots[0].endMinutes, 17 * 60);
    expect(slots[0].free, 2);
    expect(slots[0].dateKey, '2026-12-15');
    expect(slots[1].isFull, isTrue);
  });

  test('availability is null offline', () async {
    expect(await service(online: false).availability(), isNull);
  });

  test('book sends the slot, trimmed phone/note and own shop', () async {
    final sent = <Map<String, dynamic>>[];
    final s = service(
      book: (p) async => sent.add(p),
      fetchOpen: () async => _openRow,
    );
    final slot = (await s.availability())!.first;
    final outcome = await s.book(slot, phone: ' +8801700000000 ', note: '  ');
    expect(outcome, TrainingBookingOutcome.booked);
    expect(sent.single, {
      'p_slot_id': 'slot-1',
      'p_date': '2026-12-15',
      'p_phone': '+8801700000000',
      'p_note': null,
      'p_shop_id': _shop,
    });
    expect(await s.hasEverBooked(), isTrue);
    expect((await s.cachedOpenBooking())?.id, 'b-1');
  });

  test('RPC error codes map to outcomes', () {
    TrainingBookingOutcome map(String m) =>
        TrainingBookingService.outcomeForError(Exception(m));
    expect(map('P0001: already_booked'), TrainingBookingOutcome.alreadyBooked);
    expect(map('duplicate key 23505'), TrainingBookingOutcome.alreadyBooked);
    expect(map('slot_full'), TrainingBookingOutcome.slotFull);
    expect(map('slot_in_past'), TrainingBookingOutcome.slotUnavailable);
    expect(map('slot_not_found'), TrainingBookingOutcome.slotUnavailable);
    expect(map('relation does not exist'), TrainingBookingOutcome.failed);
  });

  test('offline sends nothing', () async {
    var calls = 0;
    final s = service(online: false, book: (_) async => calls++);
    final slot = TrainingSlot.fromRow(_slotRow());
    expect(await s.book(slot), TrainingBookingOutcome.offline);
    expect(calls, 0);
  });

  test('openBooking reads the server and falls back to the cache', () async {
    final booking = await service(fetchOpen: () async => _openRow).openBooking();
    expect(booking?.status, 'requested');
    expect(booking?.startMinutes, 15 * 60);
    final offline = await service(
      fetchOpen: () async => throw Exception('offline'),
    ).openBooking();
    expect(offline?.id, 'b-1');
  });

  test('cancel clears the cached booking', () async {
    final s = service(fetchOpen: () async => _openRow);
    await s.openBooking();
    expect(await s.cancel(), isTrue);
    expect(await s.cachedOpenBooking(), isNull);
    expect(await service(online: false).cancel(), isFalse);
  });

  test('phone numbers are shown as +880…', () {
    expect(TrainingBookingService.normalizePhone('01700000000'), '+8801700000000');
    expect(TrainingBookingService.normalizePhone('8801700000000'), '+8801700000000');
    expect(TrainingBookingService.normalizePhone(' '), isNull);
  });
}
