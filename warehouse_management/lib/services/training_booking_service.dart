import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/services/business_profile_service.dart';
import 'package:wavezly/services/user_service.dart';
import 'package:wavezly/sync/connectivity_service.dart';

/// What happened to a "স্লট বুক করুন" request.
enum TrainingBookingOutcome {
  /// A new row was inserted.
  booked,

  /// The user already has an open booking.
  alreadyBooked,

  /// Someone took the last place in that slot first.
  slotFull,

  /// The slot was switched off, or its time has passed.
  slotUnavailable,

  /// No internet: nothing was sent.
  offline,

  /// Not signed in, table missing, …
  failed,
}

/// One bookable window on one day, from `training_slot_availability`.
@immutable
class TrainingSlot {
  const TrainingSlot({
    required this.slotId,
    required this.date,
    required this.startMinutes,
    required this.endMinutes,
    required this.capacity,
    required this.booked,
  });

  factory TrainingSlot.fromRow(Map<String, dynamic> row) => TrainingSlot(
        slotId: row['slot_id'] as String,
        date: DateTime.parse(row['slot_date'] as String),
        startMinutes: parseMinutes(row['start_time'] as String),
        endMinutes: parseMinutes(row['end_time'] as String),
        capacity: (row['capacity'] as num).toInt(),
        booked: (row['booked'] as num).toInt(),
      );

  final String slotId;

  /// The calendar day (time 00:00).
  final DateTime date;

  /// Minutes after midnight, Dhaka time.
  final int startMinutes;
  final int endMinutes;
  final int capacity;
  final int booked;

  int get free => (capacity - booked).clamp(0, capacity);
  bool get isFull => free == 0;

  /// "2026-12-15" as the RPC expects it.
  String get dateKey => dateKeyOf(date);
}

/// The user's own booking.
@immutable
class TrainingBooking {
  const TrainingBooking({
    required this.id,
    required this.status,
    this.slotDate,
    this.startMinutes,
    this.endMinutes,
    this.scheduledAt,
    this.phone,
  });

  factory TrainingBooking.fromRow(Map<String, dynamic> row) {
    final start = row['slot_start'] as String?;
    final end = row['slot_end'] as String?;
    final date = row['slot_date'] as String?;
    final scheduled = row['scheduled_at'] as String?;
    return TrainingBooking(
      id: row['id'] as String,
      status: row['status'] as String? ?? 'requested',
      slotDate: date == null ? null : DateTime.parse(date),
      startMinutes: start == null ? null : parseMinutes(start),
      endMinutes: end == null ? null : parseMinutes(end),
      scheduledAt:
          scheduled == null ? null : DateTime.parse(scheduled).toLocal(),
      phone: row['phone'] as String?,
    );
  }

  final String id;

  /// requested | scheduled | done | cancelled
  final String status;
  final DateTime? slotDate;
  final int? startMinutes;
  final int? endMinutes;

  /// The exact call time once the team has scheduled it.
  final DateTime? scheduledAt;
  final String? phone;

  bool get isScheduled => status == 'scheduled';
  bool get hasSlot =>
      slotDate != null && startMinutes != null && endMinutes != null;

  Map<String, dynamic> toRow() => {
        'id': id,
        'status': status,
        if (slotDate != null) 'slot_date': dateKeyOf(slotDate!),
        if (startMinutes != null) 'slot_start': formatMinutes(startMinutes!),
        if (endMinutes != null) 'slot_end': formatMinutes(endMinutes!),
        if (scheduledAt != null)
          'scheduled_at': scheduledAt!.toUtc().toIso8601String(),
        if (phone != null) 'phone': phone,
      };
}

/// "15:00:00" / "15:00" → 900.
int parseMinutes(String time) {
  final parts = time.split(':');
  return int.parse(parts[0]) * 60 + int.parse(parts[1]);
}

/// 900 → "15:00".
String formatMinutes(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

/// 2026-12-15 → "2026-12-15".
String dateKeyOf(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Training-call slot bookings (`training_call_slots`, `training_bookings`
/// and the RPCs in `20261221_training_call_slots.sql`).
///
/// Server-only (no SQLite copy), so booking needs the internet. The user's
/// open booking is cached in SharedPreferences so Home and the call tab can
/// show it offline.
class TrainingBookingService {
  TrainingBookingService({
    Future<bool> Function()? isOnline,
    Future<List<Map<String, dynamic>>> Function(int days)? fetchAvailability,
    Future<Map<String, dynamic>?> Function()? fetchOpenBooking,
    Future<bool> Function()? fetchEverBooked,
    Future<void> Function(Map<String, dynamic> params)? bookRpc,
    Future<void> Function()? cancelRpc,
    Future<String?> Function()? userPhone,
    String? Function()? userId,
    String? Function()? shopId,
  })  : _isOnline = isOnline ?? ConnectivityService().checkOnline,
        _fetchAvailability = fetchAvailability ?? _availabilityFromSupabase,
        _fetchOpenBooking = fetchOpenBooking ?? _openBookingFromSupabase,
        _fetchEverBooked = fetchEverBooked ?? _everBookedFromSupabase,
        _bookRpc = bookRpc ?? _bookFromSupabase,
        _cancelRpc = cancelRpc ?? _cancelFromSupabase,
        _userPhone = userPhone ?? _phoneFromProfile,
        _userId = userId ?? (() => SupabaseConfig.client.auth.currentUser?.id),
        _shopId =
            shopId ?? (() => BusinessProfileService.instance.activeBusinessId);

  static const String openCacheKey = 'training_booking_open_row';
  static const String everBookedKeyPrefix = 'training_booking_made_';
  static const String table = 'training_bookings';

  final Future<bool> Function() _isOnline;
  final Future<List<Map<String, dynamic>>> Function(int days)
      _fetchAvailability;
  final Future<Map<String, dynamic>?> Function() _fetchOpenBooking;
  final Future<bool> Function() _fetchEverBooked;
  final Future<void> Function(Map<String, dynamic> params) _bookRpc;
  final Future<void> Function() _cancelRpc;
  final Future<String?> Function() _userPhone;
  final String? Function() _userId;
  final String? Function() _shopId;

  static final RegExp _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  // ---- Supabase defaults --------------------------------------------------

  static Future<List<Map<String, dynamic>>> _availabilityFromSupabase(
    int days,
  ) async {
    final rows = await SupabaseConfig.client
        .rpc('training_slot_availability', params: {'p_days': days});
    return (rows as List).cast<Map<String, dynamic>>();
  }

  static Future<Map<String, dynamic>?> _openBookingFromSupabase() async {
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return null;
    final rows = await SupabaseConfig.client
        .from(table)
        .select('id,status,slot_date,slot_start,slot_end,scheduled_at,phone')
        .eq('user_id', userId)
        .inFilter('status', ['requested', 'scheduled'])
        .order('created_at', ascending: false)
        .limit(1);
    final list = rows as List;
    return list.isEmpty ? null : list.first as Map<String, dynamic>;
  }

  static Future<bool> _everBookedFromSupabase() async {
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return false;
    final rows = await SupabaseConfig.client
        .from(table)
        .select('id')
        .eq('user_id', userId)
        .limit(1);
    return (rows as List).isNotEmpty;
  }

  static Future<void> _bookFromSupabase(Map<String, dynamic> params) =>
      SupabaseConfig.client.rpc('book_training_slot', params: params);

  static Future<void> _cancelFromSupabase() =>
      SupabaseConfig.client.rpc('cancel_my_training_booking');

  static Future<String?> _phoneFromProfile() async {
    try {
      final profile = await UserService().getCurrentUserProfile();
      final phone = normalizePhone(profile?.phone);
      if (phone != null) return phone;
    } catch (e) {
      debugPrint('TrainingBookingService: profile phone unavailable: $e');
    }
    return normalizePhone(SupabaseConfig.client.auth.currentUser?.phone);
  }

  /// "8801…" / "01…" / "+880…" → "+8801…"; other numbers are kept as typed.
  static String? normalizePhone(String? raw) {
    final phone = raw?.trim() ?? '';
    if (phone.isEmpty) return null;
    final digits = phone.replaceAll(RegExp('[^0-9]'), '');
    if (digits.startsWith('880') && digits.length == 13) return '+$digits';
    if (digits.startsWith('01') && digits.length == 11) return '+88$digits';
    return phone;
  }

  // ---- API ---------------------------------------------------------------

  /// The number the team will call (the user's own), or null.
  Future<String?> userPhone() => _userPhone();

  /// Whether the device is online (to tell "offline" from "server error").
  Future<bool> isOnline() => _isOnline();

  /// Bookable slots for the next [days] days, or null when offline or the
  /// server could not be reached.
  Future<List<TrainingSlot>?> availability({int days = 7}) async {
    if (!await _isOnline()) return null;
    try {
      final rows = await _fetchAvailability(days);
      return rows.map(TrainingSlot.fromRow).toList();
    } catch (e) {
      debugPrint('TrainingBookingService: availability failed: $e');
      return null;
    }
  }

  /// The user's 'requested' or 'scheduled' booking, or null. Offline (or on
  /// any error) the last known answer.
  Future<TrainingBooking?> openBooking() async {
    try {
      final row = await _fetchOpenBooking();
      await _rememberOpen(row);
      if (row != null) await _rememberEverBooked();
      return row == null ? null : TrainingBooking.fromRow(row);
    } catch (e) {
      debugPrint('TrainingBookingService: open check failed: $e');
      return cachedOpenBooking();
    }
  }

  /// The last open booking seen, without a network call.
  Future<TrainingBooking?> cachedOpenBooking() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(openCacheKey);
      if (raw == null) return null;
      return TrainingBooking.fromRow(
        (jsonDecode(raw) as Map).cast<String, dynamic>(),
      );
    } catch (_) {
      return null;
    }
  }

  /// True once the user has booked a call at least once (Home's
  /// "যোগাযোগ করুন" step). Remembered, so it stays done offline.
  Future<bool> hasEverBooked() async {
    final key = _everBookedKey();
    if (key == null) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(key) ?? false) return true;
      final ever = await _fetchEverBooked();
      if (ever) await prefs.setBool(key, true);
      return ever;
    } catch (_) {
      return false;
    }
  }

  /// Books [slot] for the user.
  Future<TrainingBookingOutcome> book(
    TrainingSlot slot, {
    String? phone,
    String? note,
  }) async {
    if (!await _isOnline()) return TrainingBookingOutcome.offline;
    if (_userId() == null) return TrainingBookingOutcome.failed;
    final shopId = _shopId();
    final trimmedPhone = phone?.trim() ?? '';
    final trimmedNote = note?.trim() ?? '';
    try {
      await _bookRpc({
        'p_slot_id': slot.slotId,
        'p_date': slot.dateKey,
        'p_phone': trimmedPhone.isEmpty ? null : trimmedPhone,
        'p_note': trimmedNote.isEmpty ? null : trimmedNote,
        'p_shop_id': shopId != null && _uuid.hasMatch(shopId) ? shopId : null,
      });
      await _rememberEverBooked();
      // Read the stored row back so the cache carries its id.
      await openBooking();
      return TrainingBookingOutcome.booked;
    } catch (e) {
      final outcome = outcomeForError(e);
      if (outcome == TrainingBookingOutcome.alreadyBooked) {
        await _rememberEverBooked();
      } else {
        debugPrint('TrainingBookingService: booking failed: $e');
      }
      return outcome;
    }
  }

  /// Maps the RPC's error codes (see the migration) to an outcome.
  @visibleForTesting
  static TrainingBookingOutcome outcomeForError(Object e) {
    final text = e.toString().toLowerCase();
    if (text.contains('already_booked') ||
        text.contains('23505') ||
        text.contains('duplicate')) {
      return TrainingBookingOutcome.alreadyBooked;
    }
    if (text.contains('slot_full')) return TrainingBookingOutcome.slotFull;
    if (text.contains('slot_not_found') || text.contains('slot_in_past')) {
      return TrainingBookingOutcome.slotUnavailable;
    }
    return TrainingBookingOutcome.failed;
  }

  /// Cancels the user's open booking. False when offline or it failed.
  Future<bool> cancel() async {
    if (!await _isOnline()) return false;
    try {
      await _cancelRpc();
      await _rememberOpen(null);
      return true;
    } catch (e) {
      debugPrint('TrainingBookingService: cancel failed: $e');
      return false;
    }
  }

  String? _everBookedKey() {
    final id = _userId();
    return id == null ? null : '$everBookedKeyPrefix$id';
  }

  Future<void> _rememberOpen(Map<String, dynamic>? row) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (row == null) {
        await prefs.remove(openCacheKey);
      } else {
        await prefs.setString(
          openCacheKey,
          jsonEncode(TrainingBooking.fromRow(row).toRow()),
        );
      }
    } catch (_) {}
  }

  Future<void> _rememberEverBooked() async {
    final key = _everBookedKey();
    if (key == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, true);
    } catch (_) {}
  }
}
