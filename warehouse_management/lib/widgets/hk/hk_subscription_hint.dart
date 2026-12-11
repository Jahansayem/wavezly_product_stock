import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/screens/subscription_screen.dart';
import 'package:wavezly/services/billing_access_service.dart';
import 'package:wavezly/utils/color_palette.dart';

/// "ⓘ সাবস্ক্রিপশন কিনতে এখানে ক্লিক করুন →": a 48dp blue-50 box with a 1dp
/// primary border that opens the subscription screen. For entry forms (due,
/// sell payment). Shows only while the shop is on trial, in grace or read
/// only, unless [alwaysShow].
class HkSubscriptionHint extends StatelessWidget {
  const HkSubscriptionHint({super.key, this.alwaysShow = false});

  final bool alwaysShow;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: BillingAccessService.instance.entitlementNotifier,
      builder: (context, entitlement, _) {
        final show = alwaysShow ||
            (entitlement != null &&
                (entitlement.isTrialing ||
                    entitlement.isGrace ||
                    entitlement.readOnly));
        if (!show) return const SizedBox.shrink();
        final s = AppStrings.maybeOf(context);
        return Material(
          color: ColorPalette.blue50,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(HkRadius.card),
            side: const BorderSide(color: ColorPalette.primary),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: HkSize.minTap),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline,
                        size: 20, color: ColorPalette.primary),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text.rich(
                        TextSpan(
                          style: HkText.body,
                          children: [
                            TextSpan(text: '${s.subHintPrefix} '),
                            TextSpan(
                              text: s.subHintLink,
                              style: HkText.body.copyWith(
                                color: ColorPalette.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_forward,
                        size: 18, color: ColorPalette.primary),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
