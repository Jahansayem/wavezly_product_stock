import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/services/business_profile_service.dart';
import 'package:wavezly/services/user_service.dart';
import 'package:wavezly/sync/connectivity_service.dart';

/// What happened to a "ট্রেনিং বুক করুন" request.
enum TrainingBookingOutcome {
  /// A new row was inserted.
  booked,

  /// The user already has an open booking (the unique index said so).
  alreadyBooked,

  /// No internet: nothing was sent.
  offline,

  /// Not signed in, table missing, RLS, …
  failed,
}

/// Training-call requests in the Supabase `training_bookings` table.
///
/// The table is server-only (no SQLite copy), so the sync queue cannot carry
/// it: booking needs the internet. The last known "has an open booking"
/// answer is kept in SharedPreferences, so the button stays disabled when
/// the tab is reopened offline.
class TrainingBookingService {
  TrainingBookingService({
    Future<bool> Function()? isOnline,
    Future<bool> Function()? fetchHasOpen,
    Future<void> Function(Map<String, dynamic> row)? insert,
    Future<String?> Function()? userPhone,
    String? Function()? userId,
    String? Function()? shopId,
  })  : _isOnline = isOnline ?? ConnectivityService().checkOnline,
        _fetchHasOpen = fetchHasOpen ?? _fetchHasOpenFromSupabase,
        _insert = insert ?? _insertToSupabase,
        _userPhone = userPhone ?? _phoneFromProfile,
        _userId = userId ?? (() => SupabaseConfig.client.auth.currentUser?.id),
        _shopId = shopId ?? (() => BusinessProfileService.instance.activeBusinessId);

  static const String cacheKey = 'training_booking_open';
  static const String table = 'training_bookings';

  final Future<bool> Function() _isOnline;
  final Future<bool> Function() _fetchHasOpen;
  final Future<void> Function(Map<String, dynamic> row) _insert;
  final Future<String?> Function() _userPhone;
  final String? Function() _userId;
  final String? Function() _shopId;

  static final RegExp _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  static Future<bool> _fetchHasOpenFromSupabase() async {
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return false;
    final rows = await SupabaseConfig.client
        .from(table)
        .select('id')
        .eq('user_id', userId)
        .inFilter('status', ['requested', 'scheduled'])
        .limit(1);
    return (rows as List).isNotEmpty;
  }

  static Future<void> _insertToSupabase(Map<String, dynamic> row) =>
      SupabaseConfig.client.from(table).insert(row);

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
  @visibleForTesting
  static String? normalizePhone(String? raw) {
    final phone = raw?.trim() ?? '';
    if (phone.isEmpty) return null;
    final digits = phone.replaceAll(RegExp('[^0-9]'), '');
    if (digits.startsWith('880') && digits.length == 13) return '+$digits';
    if (digits.startsWith('01') && digits.length == 11) return '+88$digits';
    return phone;
  }

  /// The number the team will call (the user's own), or null.
  Future<String?> userPhone() => _userPhone();

  /// True when the user has a 'requested' or 'scheduled' booking. Offline
  /// (or on any error) the last known answer.
  Future<bool> hasOpenBooking() async {
    try {
      final open = await _fetchHasOpen();
      await _remember(open);
      return open;
    } catch (e) {
      debugPrint('TrainingBookingService: open check failed: $e');
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(cacheKey) ?? false;
    }
  }

  /// Sends one booking request for [phone].
  Future<TrainingBookingOutcome> book({String? phone}) async {
    if (!await _isOnline()) return TrainingBookingOutcome.offline;
    final userId = _userId();
    if (userId == null) return TrainingBookingOutcome.failed;
    final shopId = _shopId();
    final trimmed = phone?.trim();
    try {
      await _insert({
        'user_id': userId,
        if (shopId != null && _uuid.hasMatch(shopId)) 'shop_id': shopId,
        if (trimmed != null && trimmed.isNotEmpty) 'phone': trimmed,
        'status': 'requested',
      });
      await _remember(true);
      return TrainingBookingOutcome.booked;
    } catch (e) {
      final text = e.toString().toLowerCase();
      if (text.contains('23505') || text.contains('duplicate')) {
        await _remember(true);
        return TrainingBookingOutcome.alreadyBooked;
      }
      debugPrint('TrainingBookingService: booking failed: $e');
      return TrainingBookingOutcome.failed;
    }
  }

  Future<void> _remember(bool open) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(cacheKey, open);
    } catch (_) {}
  }
}
