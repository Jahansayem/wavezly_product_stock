import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/models/subscription_purchase.dart';
import 'package:wavezly/utils/color_palette.dart';

/// One payment method on the payment screen: gray-50 tile, 1dp border,
/// radius 8, a coloured mark (the provider's own colour, no logo artwork)
/// over the name in 16sp.
class PaymentMethodTile extends StatelessWidget {
  const PaymentMethodTile({
    super.key,
    required this.label,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  /// A tile for a mobile-banking [channel] (bKash, Nagad, Rocket, …).
  factory PaymentMethodTile.channel({
    Key? key,
    required SubscriptionPaymentChannel channel,
    required VoidCallback onTap,
  }) =>
      PaymentMethodTile(
        key: key,
        label: channel.labelBn,
        color: colorFor(channel.method),
        icon: channel.method == 'eps'
            ? Icons.credit_card_rounded
            : Icons.phone_android_rounded,
        onTap: onTap,
      );

  /// The manual-payment tile that opens WhatsApp.
  factory PaymentMethodTile.whatsApp({
    Key? key,
    required String label,
    required VoidCallback onTap,
  }) =>
      PaymentMethodTile(
        key: key,
        label: label,
        color: whatsAppGreen,
        icon: Icons.chat_rounded,
        onTap: onTap,
      );

  final String label;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  static const Color bkashPink = Color(0xFFE2136E);
  static const Color nagadOrange = Color(0xFFEC1C24);
  static const Color rocketPurple = Color(0xFF8C3494);
  static const Color whatsAppGreen = Color(0xFF25D366);
  static const Color epsGreen = Color(0xFF0B9444);

  /// The mark colour for a channel's `method`.
  static Color colorFor(String method) => switch (method.toLowerCase()) {
        'bkash' => bkashPink,
        'nagad' => nagadOrange,
        'rocket' => rocketPurple,
        'eps' => epsGreen,
        _ => ColorPalette.primary,
      };

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: ColorPalette.gray50,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HkRadius.card),
          side: const BorderSide(color: ColorPalette.gray200),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: ColorPalette.surface, size: 26),
              ),
              const SizedBox(height: 10),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.notoSansBengali(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: ColorPalette.gray800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
