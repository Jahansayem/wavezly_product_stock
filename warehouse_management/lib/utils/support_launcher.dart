import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wavezly/utils/color_palette.dart';

/// Opens the support chat, falling back when WhatsApp is not installed:
/// WhatsApp app -> https://wa.me in the browser -> phone call.
class SupportLauncher {
  SupportLauncher._();

  /// Support WhatsApp number, digits only with country code.
  static const String supportWhatsAppNumber = '8801707346634';

  /// Support hotline, dialled by [callSupport].
  static const String supportCallNumber = '+8809649132132';
  static final Uri supportCallUri = Uri.parse('tel:$supportCallNumber');

  static Future<bool> _tryLaunch(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // No app can handle this link (e.g. WhatsApp not installed).
      return false;
    }
  }

  /// Returns true when one of the three options opened.
  /// [text] pre-fills the message.
  static Future<bool> openChat({
    String number = supportWhatsAppNumber,
    String? text,
  }) async {
    final digits = number.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return false;
    final query =
        (text ?? '').isEmpty ? '' : 'text=${Uri.encodeComponent(text!)}';

    if (await _tryLaunch(Uri.parse(
        'whatsapp://send?phone=$digits${query.isEmpty ? '' : '&$query'}'))) {
      return true;
    }
    if (await _tryLaunch(
        Uri.parse('https://wa.me/$digits${query.isEmpty ? '' : '?$query'}'))) {
      return true;
    }
    return _tryLaunch(Uri.parse('tel:+$digits'));
  }

  /// [openChat] plus a Bengali message when nothing could be opened.
  static Future<void> openSupportChat(
    BuildContext context, {
    String number = supportWhatsAppNumber,
    String? text,
  }) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final opened = await openChat(number: number, text: text);
    if (opened || messenger == null) return;

    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ColorPalette.red500,
        content: Text(
          'WhatsApp, ব্রাউজার বা কল কোনোটিই খোলা যায়নি। '
          'সাপোর্ট নম্বর: +$number',
          style: GoogleFonts.notoSansBengali(color: Colors.white),
        ),
      ),
    );
  }

  /// Dials the support hotline, with a Bengali message when no dialer opens.
  static Future<void> callSupport(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (await _tryLaunch(supportCallUri) || messenger == null) return;

    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ColorPalette.red500,
        content: Text(
          'কল করা যায়নি। সাপোর্ট নম্বর: $supportCallNumber',
          style: GoogleFonts.notoSansBengali(color: Colors.white),
        ),
      ),
    );
  }
}
