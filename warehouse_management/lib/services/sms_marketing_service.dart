import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wavezly/config/supabase_config.dart';

/// SMS credit balance of the shop (the effective owner).
class SmsBalance {
  final int sms;
  final int minutes;

  const SmsBalance({required this.sms, required this.minutes});

  /// Balance of an owner who has not sent anything yet: the free start.
  static const SmsBalance initial = SmsBalance(sms: 10, minutes: 0);
}

/// One row of ম্যাসেজ হিস্টোরি.
class SmsLogEntry {
  final String id;
  final String kind;
  final String phone;
  final String? name;
  final String message;
  final int segments;
  final bool sent;
  final String? error;
  final DateTime createdAt;

  const SmsLogEntry({
    required this.id,
    required this.kind,
    required this.phone,
    required this.name,
    required this.message,
    required this.segments,
    required this.sent,
    required this.error,
    required this.createdAt,
  });

  factory SmsLogEntry.fromJson(Map<String, dynamic> json) => SmsLogEntry(
        id: json['id'] as String,
        kind: json['kind'] as String,
        phone: json['recipient_phone'] as String,
        name: json['recipient_name'] as String?,
        message: json['message'] as String,
        segments: (json['segments'] as num).toInt(),
        sent: json['status'] == 'sent',
        error: json['error'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      );
}

/// An SMS pack the shop can buy.
class SmsPack {
  final String id;
  final String code;
  final String titleBn;
  final int smsCount;
  final num priceBdt;

  const SmsPack({
    required this.id,
    required this.code,
    required this.titleBn,
    required this.smsCount,
    required this.priceBdt,
  });

  factory SmsPack.fromJson(Map<String, dynamic> json) => SmsPack(
        id: json['id'] as String,
        code: json['code'] as String,
        titleBn: json['title_bn'] as String,
        smsCount: (json['sms_count'] as num).toInt(),
        priceBdt: json['price_bdt'] as num,
      );
}

/// A bought pack waiting for admin approval.
class SmsPackRequest {
  final String id;
  final String packTitleBn;
  final int smsCount;
  final num amountBdt;
  final String status;
  final String transactionId;
  final DateTime createdAt;

  const SmsPackRequest({
    required this.id,
    required this.packTitleBn,
    required this.smsCount,
    required this.amountBdt,
    required this.status,
    required this.transactionId,
    required this.createdAt,
  });

  factory SmsPackRequest.fromJson(Map<String, dynamic> json) => SmsPackRequest(
        id: json['id'] as String,
        packTitleBn: json['pack_title_bn'] as String,
        smsCount: (json['sms_count'] as num).toInt(),
        amountBdt: json['amount_bdt'] as num,
        status: json['status'] as String,
        transactionId: json['transaction_id'] as String,
        createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      );
}

/// Reads the server-only SMS tables: balance, send log, packs and pack
/// requests. Sending itself is [SmsService.sendViaServer].
class SmsMarketingService {
  SmsMarketingService({SupabaseClient? client})
      : _client = client ?? SupabaseConfig.client;

  final SupabaseClient _client;

  Future<SmsBalance> getBalance() async {
    final ownerId = await _effectiveOwnerId();
    final row = await _client
        .from('sms_credits')
        .select('balance, minutes_balance')
        .eq('owner_id', ownerId)
        .maybeSingle();
    if (row == null) return SmsBalance.initial;
    return SmsBalance(
      sms: (row['balance'] as num).toInt(),
      minutes: (row['minutes_balance'] as num?)?.toInt() ?? 0,
    );
  }

  /// Newest first. Pass the oldest [DateTime] shown as [before] for the next
  /// page.
  Future<List<SmsLogEntry>> getLogs({int limit = 30, DateTime? before}) async {
    final ownerId = await _effectiveOwnerId();
    var query = _client.from('sms_logs').select().eq('owner_id', ownerId);
    if (before != null) {
      query = query.lt('created_at', before.toUtc().toIso8601String());
    }
    final rows = await query.order('created_at', ascending: false).limit(limit);
    return (rows as List<dynamic>)
        .map((r) => SmsLogEntry.fromJson(r as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<List<SmsPack>> getPacks() async {
    final rows = await _client
        .from('sms_packs')
        .select()
        .eq('is_active', true)
        .order('sort_order');
    return (rows as List<dynamic>)
        .map((r) => SmsPack.fromJson(r as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<SmsPackRequest?> pendingPackRequest() async {
    final ownerId = await _effectiveOwnerId();
    final row = await _client
        .from('sms_pack_requests')
        .select()
        .eq('owner_id', ownerId)
        .eq('status', 'pending')
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return row == null ? null : SmsPackRequest.fromJson(row);
  }

  /// The server copies count and price from the pack; the values sent here
  /// only satisfy the not-null columns.
  Future<SmsPackRequest> submitPackRequest({
    required SmsPack pack,
    required String channelId,
    required String transactionId,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AuthException('Please log in to buy SMS.');
    }
    final row = await _client
        .from('sms_pack_requests')
        .insert({
          'owner_id': await _effectiveOwnerId(),
          'submitted_by': user.id,
          'pack_id': pack.id,
          'channel_id': channelId,
          'pack_title_bn': pack.titleBn,
          'sms_count': pack.smsCount,
          'amount_bdt': pack.priceBdt,
          'transaction_id': transactionId.trim(),
          'status': 'pending',
        })
        .select()
        .single();
    return SmsPackRequest.fromJson(row);
  }

  String? _cachedOwnerId;

  Future<String> _effectiveOwnerId() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AuthException('Please log in.');
    }
    if (_cachedOwnerId != null) return _cachedOwnerId!;
    final profile = await _client
        .from('profiles')
        .select('owner_id')
        .eq('id', user.id)
        .maybeSingle();
    final ownerId = profile?['owner_id'] as String?;
    return _cachedOwnerId =
        ownerId == null || ownerId.isEmpty ? user.id : ownerId;
  }
}
