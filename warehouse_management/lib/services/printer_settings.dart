import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Receipt printer settings (প্রিন্টার), persisted in SharedPreferences.
///
/// Follows the [CurrencySettings] pattern: call [initialize] once at startup,
/// listen to the notifiers to rebuild, and change values with the setters.
class PrinterSettings {
  PrinterSettings._();

  static const String _paperKey = 'printer_paper_mm';
  static const String _autoPrintKey = 'printer_auto_print';
  static const String _logoKey = 'printer_show_logo';
  static const String _qrKey = 'printer_show_qr';
  static const String _footerKey = 'printer_footer_text';
  static const String _macKey = 'printer_saved_mac';
  static const String _nameKey = 'printer_saved_name';

  static const List<int> allowedPaperSizes = [58, 80];
  static const int defaultPaperMm = 58;
  static const String defaultFooter = 'আবার আসবেন, ধন্যবাদ!';

  /// Paper width in millimetres: 58 or 80.
  static final ValueNotifier<int> paperMm = ValueNotifier<int>(defaultPaperMm);
  static final ValueNotifier<bool> autoPrintAfterSale =
      ValueNotifier<bool>(false);
  static final ValueNotifier<bool> showLogo = ValueNotifier<bool>(true);
  static final ValueNotifier<bool> showQr = ValueNotifier<bool>(false);
  static final ValueNotifier<String> footerText =
      ValueNotifier<String>(defaultFooter);

  /// The last printer the user connected to, for auto-reconnect.
  static final ValueNotifier<String?> savedPrinterMac =
      ValueNotifier<String?>(null);
  static final ValueNotifier<String?> savedPrinterName =
      ValueNotifier<String?>(null);

  /// Notifies when any receipt-layout setting changes (for the live preview).
  static Listenable get layoutListenable =>
      Listenable.merge([paperMm, showLogo, showQr, footerText]);

  static Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final paper = prefs.getInt(_paperKey);
      paperMm.value =
          allowedPaperSizes.contains(paper) ? paper! : defaultPaperMm;
      autoPrintAfterSale.value = prefs.getBool(_autoPrintKey) ?? false;
      showLogo.value = prefs.getBool(_logoKey) ?? true;
      showQr.value = prefs.getBool(_qrKey) ?? false;
      footerText.value = prefs.getString(_footerKey) ?? defaultFooter;
      savedPrinterMac.value = prefs.getString(_macKey);
      savedPrinterName.value = prefs.getString(_nameKey);
    } catch (_) {
      // Keep defaults.
    }
  }

  static Future<void> setPaperMm(int value) async {
    if (!allowedPaperSizes.contains(value)) return;
    paperMm.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_paperKey, value);
  }

  static Future<void> setAutoPrintAfterSale(bool value) async {
    autoPrintAfterSale.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoPrintKey, value);
  }

  static Future<void> setShowLogo(bool value) async {
    showLogo.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_logoKey, value);
  }

  static Future<void> setShowQr(bool value) async {
    showQr.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_qrKey, value);
  }

  static Future<void> setFooterText(String value) async {
    footerText.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_footerKey, value);
  }

  static Future<void> setSavedPrinter({String? mac, String? name}) async {
    savedPrinterMac.value = mac;
    savedPrinterName.value = name;
    final prefs = await SharedPreferences.getInstance();
    if (mac == null) {
      await prefs.remove(_macKey);
      await prefs.remove(_nameKey);
    } else {
      await prefs.setString(_macKey, mac);
      await prefs.setString(_nameKey, name ?? mac);
    }
  }
}
