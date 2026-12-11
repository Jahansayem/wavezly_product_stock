import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/utils/support_launcher.dart';

/// Calls and WhatsApp chats with a contact's phone number.
class PhoneLauncher {
  PhoneLauncher._();

  /// Digits only, with Bengali digits turned into English ones. Keeps a
  /// leading `+` so international numbers dial correctly.
  static String cleanNumber(String? phone) {
    if (phone == null) return '';
    final english = NumberFormatter.bengaliToEnglish(phone.trim());
    final digits = english.replaceAll(RegExp('[^0-9]'), '');
    if (digits.isEmpty) return '';
    return english.startsWith('+') ? '+$digits' : digits;
  }

  /// WhatsApp needs the country code: a Bangladeshi `01XXXXXXXXX` becomes
  /// `8801XXXXXXXXX`; a number that already has a country code stays as is.
  static String toWhatsAppDigits(String? phone) {
    final digits = cleanNumber(phone).replaceAll('+', '');
    if (digits.startsWith('880')) return digits;
    if (digits.startsWith('01') && digits.length == 11) return '88$digits';
    return digits;
  }

  /// Opens the dialer with [phone].
  static Future<void> callNumber(BuildContext context, String? phone) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final number = cleanNumber(phone);
    if (number.isEmpty) {
      _showError(messenger, 'এই যোগাযোগের কোনো ফোন নম্বর নেই');
      return;
    }

    var opened = false;
    try {
      opened = await launchUrl(Uri(scheme: 'tel', path: number));
    } catch (_) {
      opened = false;
    }
    if (!opened) _showError(messenger, 'কল করা যায়নি। নম্বর: $number');
  }

  /// Opens a WhatsApp chat with [phone], falling back to wa.me and then a
  /// phone call (see [SupportLauncher.openChat]).
  static Future<void> openWhatsApp(BuildContext context, String? phone) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final digits = toWhatsAppDigits(phone);
    if (digits.isEmpty) {
      _showError(messenger, 'এই যোগাযোগের কোনো ফোন নম্বর নেই');
      return;
    }

    final opened = await SupportLauncher.openChat(number: digits);
    if (!opened) {
      _showError(messenger, 'WhatsApp, ব্রাউজার বা কল কোনোটিই খোলা যায়নি');
    }
  }

  static void _showError(ScaffoldMessengerState? messenger, String text) {
    messenger?.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ColorPalette.red600,
        content: Text(
          text,
          style: GoogleFonts.notoSansBengali(color: Colors.white),
        ),
      ),
    );
  }
}
