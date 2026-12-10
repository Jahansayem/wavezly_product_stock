import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App-wide currency display settings (দশমিক পয়েন্ট).
///
/// The currency is fixed to BDT (৳). The number of decimal places shown by
/// [NumberFormatter.formatCurrency] is user-selectable: 0, 1 or 2.
class CurrencySettings {
  CurrencySettings._();

  static const String _decimalsKey = 'currency_decimals';
  static const int defaultDecimals = 2;
  static const List<int> allowedDecimals = [0, 1, 2];

  static const String currencyCode = 'BDT';
  static const String currencySymbol = '৳';

  /// Current decimal places. Listen to it to rebuild when it changes.
  static final ValueNotifier<int> decimals = ValueNotifier<int>(defaultDecimals);

  static Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      decimals.value = _normalize(prefs.getInt(_decimalsKey));
    } catch (_) {
      decimals.value = defaultDecimals;
    }
  }

  static Future<void> setDecimals(int value) async {
    final normalized = _normalize(value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_decimalsKey, normalized);
    decimals.value = normalized;
  }

  static int _normalize(int? value) {
    if (value == null || !allowedDecimals.contains(value)) {
      return defaultDecimals;
    }
    return value;
  }
}
