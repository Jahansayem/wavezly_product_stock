import 'dart:ui' show Color;

/// A mobile wallet the shop takes payments on. Shown with a generic colored
/// dot, never the provider's logo.
enum PaymentProvider { bkash, nagad, rocket }

extension PaymentProviderX on PaymentProvider {
  /// Value stored in `payment_qr.provider`.
  String get key => name;

  /// Generic dot color for this wallet.
  Color get dotColor {
    switch (this) {
      case PaymentProvider.bkash:
        return const Color(0xFFEC4899);
      case PaymentProvider.nagad:
        return const Color(0xFFF97316);
      case PaymentProvider.rocket:
        return const Color(0xFF8B5CF6);
    }
  }

  /// Bangla name, used on printed receipts (which are always Bangla).
  String get banglaLabel {
    switch (this) {
      case PaymentProvider.bkash:
        return 'বিকাশ';
      case PaymentProvider.nagad:
        return 'নগদ';
      case PaymentProvider.rocket:
        return 'রকেট';
    }
  }

  static PaymentProvider? fromKey(String? key) {
    for (final p in PaymentProvider.values) {
      if (p.key == key) return p;
    }
    return null;
  }
}

/// Account type stored in `payment_qr.account_type`.
class PaymentAccountType {
  static const String personal = 'personal';
  static const String merchant = 'merchant';
}

/// One wallet's payment QR settings for the shop (`payment_qr` table, one row
/// per provider).
class PaymentQr {
  PaymentQr({
    required this.id,
    required this.userId,
    required this.provider,
    required this.accountNumber,
    required this.createdAt,
    required this.updatedAt,
    this.accountType = PaymentAccountType.personal,
    this.accountName,
    this.qrImageUrl,
    this.printOnReceipt = false,
    this.showOnline = false,
  });

  final String id;
  final String userId;
  final PaymentProvider provider;
  final String accountType;
  final String accountNumber;
  final String? accountName;

  /// Public URL of an uploaded QR image; null to generate the QR from
  /// [accountNumber].
  final String? qrImageUrl;
  final bool printOnReceipt;
  final bool showOnline;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get hasUploadedImage => qrImageUrl != null && qrImageUrl!.isNotEmpty;

  /// Bangladeshi mobile number: 01 + operator digit 3-9 + 8 digits. Rocket
  /// account numbers add one check digit after it.
  static final RegExp _mobile = RegExp(r'^01[3-9]\d{8}$');
  static final RegExp _rocket = RegExp(r'^01[3-9]\d{8}\d?$');

  /// Normalizes input (Bangla digits, spaces, dashes, +88 prefix) to digits
  /// only; returns null when it is not a valid number for [provider].
  static String? normalizeNumber(String input, PaymentProvider provider) {
    const bangla = '০১২৩৪৫৬৭৮৯';
    var digits = input.split('').map((c) {
      final index = bangla.indexOf(c);
      return index >= 0 ? '$index' : c;
    }).join();
    digits = digits.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('880')) digits = digits.substring(2);
    final pattern = provider == PaymentProvider.rocket ? _rocket : _mobile;
    return pattern.hasMatch(digits) ? digits : null;
  }

  /// `01711234567` → `01711-234567` (Rocket's check digit stays at the end).
  static String formatNumber(String number) {
    if (number.length < 6) return number;
    return '${number.substring(0, 5)}-${number.substring(5)}';
  }

  PaymentQr copyWith({
    String? accountType,
    String? accountNumber,
    String? accountName,
    String? qrImageUrl,
    bool clearQrImage = false,
    bool? printOnReceipt,
    bool? showOnline,
    DateTime? updatedAt,
  }) {
    return PaymentQr(
      id: id,
      userId: userId,
      provider: provider,
      accountType: accountType ?? this.accountType,
      accountNumber: accountNumber ?? this.accountNumber,
      accountName: accountName ?? this.accountName,
      qrImageUrl: clearQrImage ? null : (qrImageUrl ?? this.qrImageUrl),
      printOnReceipt: printOnReceipt ?? this.printOnReceipt,
      showOnline: showOnline ?? this.showOnline,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory PaymentQr.fromMap(Map<String, dynamic> map) {
    bool asBool(dynamic v) => v == true || v == 1 || v == '1' || v == 'true';
    DateTime? asDate(dynamic v) =>
        v == null ? null : DateTime.tryParse('$v')?.toLocal();
    final created = asDate(map['created_at']) ?? DateTime.now();
    String? blank(dynamic v) {
      final s = v as String?;
      return (s == null || s.trim().isEmpty) ? null : s;
    }

    return PaymentQr(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      provider: PaymentProviderX.fromKey(map['provider'] as String?) ??
          PaymentProvider.bkash,
      accountType: map['account_type'] == PaymentAccountType.merchant
          ? PaymentAccountType.merchant
          : PaymentAccountType.personal,
      accountNumber: (map['account_number'] as String?) ?? '',
      accountName: blank(map['account_name']),
      qrImageUrl: blank(map['qr_image_url']),
      printOnReceipt: asBool(map['print_on_receipt']),
      showOnline: asBool(map['show_online']),
      createdAt: created,
      updatedAt: asDate(map['updated_at']) ?? created,
    );
  }

  /// Snake-case map whose keys match the Supabase columns exactly (the sync
  /// push sends it as-is). Flags are booleans for Postgres; the DAO stores
  /// them as 0/1 in SQLite.
  Map<String, dynamic> toMap() {
    String iso(DateTime d) => d.toUtc().toIso8601String();
    return {
      'id': id,
      'user_id': userId,
      'provider': provider.key,
      'account_type': accountType,
      'account_number': accountNumber,
      'account_name': accountName,
      'qr_image_url': qrImageUrl,
      'print_on_receipt': printOnReceipt,
      'show_online': showOnline,
      'created_at': iso(createdAt),
      'updated_at': iso(updatedAt),
    };
  }
}
