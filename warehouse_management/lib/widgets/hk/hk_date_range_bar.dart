import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/hk/hk_icon_button.dart';

/// Period summary card: solid primary (#2563EB), radius 8. White date-range
/// text on top, a yellow [label] (e.g. "মোট বিক্রি"), the white [amount], and
/// white ‹ › arrows in 48dp tap areas. [badge] sits centred above the dates
/// (e.g. the cashbox "বর্তমান বছর" pill).
///
/// Pair it with [HkPeriodChips] right below.
class HkDateRangeBar extends StatelessWidget {
  const HkDateRangeBar({
    super.key,
    required this.dateRangeText,
    this.label,
    this.amount,
    this.onPrevious,
    this.onNext,
    this.badge,
    this.isLoading = false,
  });

  final String dateRangeText;

  /// Without [label] and [amount] the bar shows only the date range (the
  /// compact bar of the business report).
  final String? label;

  /// Already formatted, normally with `formatTaka`.
  final String? amount;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final Widget? badge;
  final bool isLoading;

  /// The yellow of the label: the app-bar yellow token.
  static const Color labelColor = ColorPalette.appBarStart;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.maybeOf(context);
    const white = ColorPalette.surface;
    Widget arrow(IconData icon, String tip, VoidCallback? onTap) =>
        HkIconButton(
          icon: icon,
          iconSize: 30,
          color: onTap == null ? white.withValues(alpha: 0.4) : white,
          tooltip: tip,
          onPressed: onTap,
        );

    return Container(
      decoration: BoxDecoration(
        color: ColorPalette.primary,
        borderRadius: BorderRadius.circular(HkRadius.card),
        boxShadow: ColorPalette.cardShadow,
      ),
      padding: const EdgeInsets.symmetric(vertical: HkSpace.gap),
      child: Row(
        children: [
          arrow(Icons.chevron_left, strings.hkPrevious, onPrevious),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // The badge sits above the dates, so a long range or a
                // large system font never runs into it.
                if (badge != null) ...[badge!, const SizedBox(height: 4)],
                Text(
                  dateRangeText,
                  textAlign: TextAlign.center,
                  style: HkText.body.copyWith(color: white),
                ),
                if (label != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    label!,
                    textAlign: TextAlign.center,
                    style: HkText.stat.copyWith(color: labelColor),
                  ),
                ],
                if (amount != null) ...[
                  const SizedBox(height: 2),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 24),
                    child: isLoading
                        ? const Center(
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: white,
                              ),
                            ),
                          )
                        : Text(
                            amount!,
                            textAlign: TextAlign.center,
                            style: HkText.stat.copyWith(color: white),
                          ),
                  ),
                ],
              ],
            ),
          ),
          arrow(Icons.chevron_right, strings.hkNext, onNext),
        ],
      ),
    );
  }
}

/// Small pill for [HkDateRangeBar.badge], e.g. "বর্তমান বছর".
class HkBadgePill extends StatelessWidget {
  const HkBadgePill(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: ColorPalette.surface.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(HkRadius.pill),
      ),
      child: Text(
        text,
        style: HkText.body.copyWith(
          fontSize: 11,
          color: ColorPalette.surface,
          height: 1.4,
        ),
      ),
    );
  }
}
