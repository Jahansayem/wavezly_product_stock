/// Formats money the one way the app shows it: Bengali digits,
/// Bangladeshi grouping (১,২৩,৪৫৬), the taka sign after the number.
/// Whole amounts have no decimals; fractional amounts show exactly 2.
/// Examples: 5000 → "৫,০০০ ৳", -50 → "-৫০ ৳", 0 → "০ ৳", 12.5 → "১২.৫০ ৳".
String formatTaka(num amount) => '${NumberFormatter._formatBn(amount)} ৳';

/// Formats a count with Bengali digits and a unit: 20 → "২০ টি".
/// Same grouping and decimal rule as [formatTaka].
String formatCount(num count, {String unit = 'টি'}) {
  final number = NumberFormatter._formatBn(count);
  return unit.isEmpty ? number : '$number $unit';
}

class NumberFormatter {
  // Bengali to English digit mapping
  static const Map<String, String> _bengaliToEnglishMap = {
    '০': '0',
    '১': '1',
    '২': '2',
    '৩': '3',
    '৪': '4',
    '৫': '5',
    '৬': '6',
    '৭': '7',
    '৮': '8',
    '৯': '9',
  };

  // English to Bengali digit mapping
  static const Map<String, String> _englishToBengaliMap = {
    '0': '০',
    '1': '১',
    '2': '২',
    '3': '৩',
    '4': '৪',
    '5': '৫',
    '6': '৬',
    '7': '৭',
    '8': '৮',
    '9': '৯',
  };

  /// Convert Bengali digits to English
  /// Example: "৫০" → "50"
  static String bengaliToEnglish(String bengaliNumber) {
    if (bengaliNumber.isEmpty) return '';

    String result = bengaliNumber;
    _bengaliToEnglishMap.forEach((bengali, english) {
      result = result.replaceAll(bengali, english);
    });
    return result;
  }

  /// Convert English digits to Bengali
  /// Example: "50" → "৫০"
  static String englishToBengali(String englishNumber) {
    if (englishNumber.isEmpty) return '';

    String result = englishNumber;
    _englishToBengaliMap.forEach((english, bengali) {
      result = result.replaceAll(english, bengali);
    });
    return result;
  }

  /// Parse Bengali number string to double
  /// Example: "৫০.৫" → 50.5
  static double parseBengaliNumber(String bengaliNumber) {
    if (bengaliNumber.isEmpty) return 0.0;

    final englishNumber = bengaliToEnglish(bengaliNumber);
    return double.tryParse(englishNumber) ?? 0.0;
  }

  /// Format double to Bengali string
  /// Example: 50.5 → "৫০.৫"
  static String formatToBengali(double number, {int decimals = 0}) {
    final formatted = number.toStringAsFixed(decimals);
    return englishToBengali(formatted);
  }

  /// Format integer to Bengali string
  /// Example: 50 → "৫০"
  static String formatIntToBengali(int number) {
    return englishToBengali(number.toString());
  }

  /// Bengali digits, Bangladeshi grouping, no decimals unless fractional
  /// (then 2), minus before the digits. Used by [formatTaka]/[formatCount].
  static String _formatBn(num value) {
    // Work in paisa to avoid float noise (4570.0000001 → 4570).
    final paisa = value.isFinite ? (value * 100).round() : 0;
    if (paisa == 0) return englishToBengali('0');
    final sign = paisa < 0 ? '-' : '';
    final abs = paisa.abs();
    final whole = _groupIndian((abs ~/ 100).toString());
    final frac = abs % 100;
    final text = frac == 0 ? whole : '$whole.${frac.toString().padLeft(2, '0')}';
    return '$sign${englishToBengali(text)}';
  }

  /// Bangladeshi/Indian grouping: last three digits, then groups of two.
  /// "1234567" → "12,34,567".
  static String _groupIndian(String digits) {
    if (digits.length <= 3) return digits;
    final last3 = digits.substring(digits.length - 3);
    var rest = digits.substring(0, digits.length - 3);
    final groups = <String>[];
    while (rest.length > 2) {
      groups.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) groups.insert(0, rest);
    return '${groups.join(',')},$last3';
  }

  /// Old money format. Amounts now show one way everywhere; the
  /// দশমিক পয়েন্ট setting no longer changes them.
  @Deprecated('Use formatTaka')
  static String formatCurrency(double amount, {int? decimals}) =>
      formatTaka(amount);

  @Deprecated('Use formatTaka')
  static String formatCurrencyInt(double amount) => formatTaka(amount.round());

  /// Format date with Bangla numerals and month names
  /// Example: DateTime(2025, 1, 15) → "১৫ জানু"
  static String formatBanglaDate(DateTime date) {
    final months = {
      1: 'জানু',
      2: 'ফেব',
      3: 'মার্চ',
      4: 'এপ্রিল',
      5: 'মে',
      6: 'জুন',
      7: 'জুলাই',
      8: 'আগ',
      9: 'সেপ্ট',
      10: 'অক্টো',
      11: 'নভে',
      12: 'ডিসে',
    };

    final day = formatIntToBengali(date.day);
    final month = months[date.month] ?? '';

    return '$day $month';
  }

  /// Format full date with year: "১৫ জানু ২০২৬"
  static String formatBanglaDateFull(DateTime date) {
    return '${formatBanglaDate(date)} ${formatIntToBengali(date.year)}';
  }
}
