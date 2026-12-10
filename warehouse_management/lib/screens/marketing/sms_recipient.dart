import 'package:wavezly/utils/number_formatter.dart';

/// Someone who receives a marketing SMS.
class SmsRecipient {
  /// Local form, `01XXXXXXXXX`.
  final String phone;
  final String? name;

  /// The customer's due (positive = they owe the shop). Null when unknown,
  /// such as phonebook contacts or typed numbers.
  final double? due;

  const SmsRecipient({required this.phone, this.name, this.due});

  String get label => (name == null || name!.trim().isEmpty) ? phone : name!;

  /// `রহিম (01711...)`
  String get shortLabel {
    final n = name?.trim() ?? '';
    if (n.isEmpty) return phone;
    return '$n (${phone.substring(0, 5)}...)';
  }

  @override
  bool operator ==(Object other) =>
      other is SmsRecipient && other.phone == phone;

  @override
  int get hashCode => phone.hashCode;
}

/// `+880 1711-123456`, `৮৮০১৭১১১২৩৪৫৬`, `01711123456` -> `01711123456`.
/// Null when it is not a Bangladeshi mobile number.
String? normalizeBdMobile(String? raw) {
  if (raw == null) return null;
  var digits =
      NumberFormatter.bengaliToEnglish(raw).replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('880')) digits = digits.substring(2);
  return RegExp(r'^01[3-9]\d{8}$').hasMatch(digits) ? digits : null;
}
