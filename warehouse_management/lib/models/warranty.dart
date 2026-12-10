/// Status stored on a `warranties` row. Expiry is not a stored status: it is
/// derived from `expires_at` (see [Warranty.bucket]).
class WarrantyStatus {
  static const String active = 'active';
  static const String claimed = 'claimed';
  static const String voided = 'void';
}

/// Which tab a warranty belongs to, by time left.
enum WarrantyBucket { active, expiringSoon, expired }

/// Warranty period unit, stored on products as `warranty_unit`.
class WarrantyPeriodUnit {
  static const String day = 'day';
  static const String month = 'month';
  static const String year = 'year';

  static const List<String> values = [day, month, year];

  static String label(String unit) {
    switch (unit) {
      case day:
        return 'দিন';
      case year:
        return 'বছর';
      default:
        return 'মাস';
    }
  }
}

/// A warranty period such as "12 months" or "15 days".
class WarrantyPeriod {
  const WarrantyPeriod(this.duration, this.unit);

  final int duration;
  final String unit;

  bool get isValid => duration > 0;

  /// Whole months, rounded up for day periods (`period_months` column).
  int get months {
    switch (unit) {
      case WarrantyPeriodUnit.day:
        return (duration / 30).ceil();
      case WarrantyPeriodUnit.year:
        return duration * 12;
      default:
        return duration;
    }
  }

  DateTime expiryFrom(DateTime start) {
    switch (unit) {
      case WarrantyPeriodUnit.day:
        return start.add(Duration(days: duration));
      case WarrantyPeriodUnit.year:
        return _addMonths(start, duration * 12);
      default:
        return _addMonths(start, duration);
    }
  }

  /// Adds months, clamping the day to the target month's length
  /// (Jan 31 + 1 month = Feb 28/29).
  static DateTime _addMonths(DateTime d, int months) {
    final total = d.month - 1 + months;
    final year = d.year + total ~/ 12;
    final month = total % 12 + 1;
    final lastDay = DateTime(year, month + 1, 0).day;
    final day = d.day > lastDay ? lastDay : d.day;
    return DateTime(year, month, day, d.hour, d.minute, d.second);
  }
}

/// Warranty details entered at checkout for one cart line, before the sale
/// exists. One row is created per serial (or per unit when no serials).
class WarrantyDraft {
  const WarrantyDraft({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.period,
    this.serials = const [],
  });

  final String productId;
  final String productName;
  final int quantity;
  final WarrantyPeriod period;
  final List<String> serials;
}

/// One warrantied unit.
class Warranty {
  Warranty({
    required this.id,
    required this.userId,
    required this.productName,
    required this.soldAt,
    required this.periodMonths,
    required this.expiresAt,
    required this.createdAt,
    required this.updatedAt,
    this.status = WarrantyStatus.active,
    this.productId,
    this.saleId,
    this.customerId,
    this.customerName,
    this.customerPhone,
    this.serial,
    this.claimNotes,
    this.claimedAt,
  });

  /// Days left at which a warranty counts as "শীঘ্রই শেষ".
  static const int expiringSoonDays = 30;

  final String id;
  final String userId;
  final String? productId;
  final String productName;
  final String? saleId;
  final String? customerId;
  final String? customerName;
  final String? customerPhone;
  final String? serial;
  final DateTime soldAt;
  final int periodMonths;
  final DateTime expiresAt;
  final String status;
  final String? claimNotes;
  final DateTime? claimedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isClaimed => status == WarrantyStatus.claimed;

  bool isExpiredAt(DateTime now) => !expiresAt.isAfter(now);

  /// Whole days left (0 once expired). A part day counts as a day.
  int daysLeftAt(DateTime now) {
    if (isExpiredAt(now)) return 0;
    return (expiresAt.difference(now).inHours / 24).ceil();
  }

  /// Share of the period left, 1.0 at sale and 0.0 at expiry.
  double remainingFractionAt(DateTime now) {
    final total = expiresAt.difference(soldAt).inMinutes;
    if (total <= 0) return 0;
    final left = expiresAt.difference(now).inMinutes;
    return (left / total).clamp(0.0, 1.0);
  }

  WarrantyBucket bucketAt(DateTime now) {
    if (isExpiredAt(now)) return WarrantyBucket.expired;
    if (expiresAt.difference(now) < const Duration(days: expiringSoonDays)) {
      return WarrantyBucket.expiringSoon;
    }
    return WarrantyBucket.active;
  }

  Warranty copyWith({
    String? status,
    String? claimNotes,
    DateTime? claimedAt,
    DateTime? updatedAt,
  }) {
    return Warranty(
      id: id,
      userId: userId,
      productId: productId,
      productName: productName,
      saleId: saleId,
      customerId: customerId,
      customerName: customerName,
      customerPhone: customerPhone,
      serial: serial,
      soldAt: soldAt,
      periodMonths: periodMonths,
      expiresAt: expiresAt,
      status: status ?? this.status,
      claimNotes: claimNotes ?? this.claimNotes,
      claimedAt: claimedAt ?? this.claimedAt,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory Warranty.fromMap(Map<String, dynamic> map) {
    int asInt(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
    DateTime? asDate(dynamic v) =>
        v == null ? null : DateTime.tryParse('$v')?.toLocal();
    final created = asDate(map['created_at']) ?? DateTime.now();
    return Warranty(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      productId: map['product_id'] as String?,
      productName: (map['product_name'] as String?) ?? '',
      saleId: map['sale_id'] as String?,
      customerId: map['customer_id'] as String?,
      customerName: map['customer_name'] as String?,
      customerPhone: map['customer_phone'] as String?,
      serial: map['serial'] as String?,
      soldAt: asDate(map['sold_at']) ?? created,
      periodMonths: asInt(map['period_months']),
      expiresAt: asDate(map['expires_at']) ?? created,
      status: (map['status'] as String?) ?? WarrantyStatus.active,
      claimNotes: map['claim_notes'] as String?,
      claimedAt: asDate(map['claimed_at']),
      createdAt: created,
      updatedAt: asDate(map['updated_at']) ?? created,
    );
  }

  /// Snake-case map whose keys match the Supabase columns exactly
  /// (the sync push sends it as-is).
  Map<String, dynamic> toMap() {
    String iso(DateTime d) => d.toUtc().toIso8601String();
    return {
      'id': id,
      'user_id': userId,
      'product_id': productId,
      'product_name': productName,
      'sale_id': saleId,
      'customer_id': customerId,
      'customer_name': customerName,
      'customer_phone': customerPhone,
      'serial': serial,
      'sold_at': iso(soldAt),
      'period_months': periodMonths,
      'expires_at': iso(expiresAt),
      'status': status,
      'claim_notes': claimNotes,
      'claimed_at': claimedAt == null ? null : iso(claimedAt!),
      'created_at': iso(createdAt),
      'updated_at': iso(updatedAt),
    };
  }
}
