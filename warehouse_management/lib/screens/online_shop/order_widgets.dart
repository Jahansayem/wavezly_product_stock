import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wavezly/functions/toast.dart';
import 'package:wavezly/models/online_order.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';

/// Pieces shared by the order list and the order detail screen.

/// Opens the dialer for [phone].
Future<void> callCustomer(String phone) async {
  final uri = Uri(scheme: 'tel', path: phone);
  if (!await launchUrl(uri)) showTextToast('কল করা যায়নি');
}

/// Asks to cancel [order]. Returns the reason (may be empty), or null when
/// the user backs out.
Future<String?> showCancelOrderDialog(BuildContext context, OnlineOrder order) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('অর্ডার বাতিল করবেন?',
          style: GoogleFonts.notoSansBengali(fontWeight: FontWeight.w700)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('#${order.orderNumber} · ${order.customerName}',
              style: GoogleFonts.notoSansBengali(color: ColorPalette.gray600)),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            maxLength: 200,
            decoration: InputDecoration(
              labelText: 'কারণ (ঐচ্ছিক)',
              labelStyle: GoogleFonts.notoSansBengali(),
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text('না', style: GoogleFonts.notoSansBengali()),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: ColorPalette.red600),
          onPressed: () => Navigator.pop(ctx, controller.text),
          child: Text('বাতিল করুন', style: GoogleFonts.notoSansBengali()),
        ),
      ],
    ),
  ).whenComplete(controller.dispose);
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.background,
    required this.foreground,
    this.icon,
  });

  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 4),
        ],
        Text(label,
            style: GoogleFonts.notoSansBengali(
                fontSize: 12, fontWeight: FontWeight.w600, color: foreground)),
      ]),
    );
  }
}

class PaymentPill extends StatelessWidget {
  const PaymentPill({super.key, required this.order});
  final OnlineOrder order;

  @override
  Widget build(BuildContext context) {
    final mobile = order.paymentMethod != 'cod';
    return _Pill(
      label: order.paymentLabel,
      background: mobile ? ColorPalette.blue50 : ColorPalette.amber100,
      foreground: mobile ? ColorPalette.blue600 : ColorPalette.amber600,
    );
  }
}

class FraudPill extends StatelessWidget {
  const FraudPill({super.key, required this.order});
  final OnlineOrder order;

  @override
  Widget build(BuildContext context) {
    final risk = order.fraudRisk;
    final cancelled = order.priorCancelledCount;
    final suffix = cancelled > 0
        ? ' (${formatCount(cancelled)} বাতিল)'
        : '';
    switch (risk) {
      case FraudRisk.high:
        return _Pill(
          icon: Icons.warning_amber_rounded,
          label: 'ফ্রড ঝুঁকি: ${risk.label}$suffix',
          background: const Color(0xFFFEE2E2),
          foreground: ColorPalette.red600,
        );
      case FraudRisk.medium:
        return _Pill(
          icon: Icons.error_outline,
          label: 'ফ্রড ঝুঁকি: ${risk.label}$suffix',
          background: ColorPalette.amber100,
          foreground: ColorPalette.amber600,
        );
      case FraudRisk.low:
        return _Pill(
          icon: Icons.verified_user_outlined,
          label: 'ফ্রড ঝুঁকি: ${risk.label}',
          background: ColorPalette.blue50,
          foreground: ColorPalette.blue600,
        );
    }
  }
}

class OrderInfoRow extends StatelessWidget {
  const OrderInfoRow({
    super.key,
    required this.icon,
    required this.text,
    this.bold = false,
    this.trailing,
  });

  final IconData icon;
  final String text;
  final bool bold;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        Icon(icon, size: 18, color: ColorPalette.gray600),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text,
              style: GoogleFonts.notoSansBengali(
                fontSize: bold ? 16 : 14,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                color: bold ? ColorPalette.gray900 : ColorPalette.gray700,
              )),
        ),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

/// বাতিল · primary action · call, as in the order card design.
class OrderActionButtons extends StatelessWidget {
  const OrderActionButtons({
    super.key,
    required this.primaryLabel,
    required this.onPrimary,
    required this.onCancel,
    required this.onCall,
    this.busy = false,
  });

  final String primaryLabel;
  final VoidCallback onPrimary;
  final VoidCallback onCancel;
  final VoidCallback onCall;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
    return Row(children: [
      Expanded(
        flex: 2,
        child: OutlinedButton(
          onPressed: busy ? null : onCancel,
          style: OutlinedButton.styleFrom(
            foregroundColor: ColorPalette.red600,
            side: const BorderSide(color: ColorPalette.red600),
            minimumSize: const Size.fromHeight(46),
            shape: shape,
          ),
          child: Text('বাতিল',
              style: GoogleFonts.notoSansBengali(
                  fontSize: 15, fontWeight: FontWeight.w700)),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        flex: 3,
        child: FilledButton(
          onPressed: busy ? null : onPrimary,
          style: FilledButton.styleFrom(
            backgroundColor: ColorPalette.blue600,
            minimumSize: const Size.fromHeight(46),
            shape: shape,
          ),
          child: busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              : Text(primaryLabel,
                  style: GoogleFonts.notoSansBengali(
                      fontSize: 15, fontWeight: FontWeight.w700)),
        ),
      ),
      const SizedBox(width: 10),
      SizedBox(
        width: 46,
        height: 46,
        child: OutlinedButton(
          onPressed: onCall,
          style: OutlinedButton.styleFrom(
            padding: EdgeInsets.zero,
            shape: const CircleBorder(),
            side: const BorderSide(color: ColorPalette.gray200),
          ),
          child: const Icon(Icons.call_outlined,
              size: 20, color: ColorPalette.blue600),
        ),
      ),
    ]);
  }
}
