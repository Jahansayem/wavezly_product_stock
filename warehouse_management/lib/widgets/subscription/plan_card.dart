import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/subscription_purchase.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';

/// One package on the subscription screen.
///
/// Plain: white, 1dp gray border. Featured: yellow-50 fill, amber border.
/// Selected: blue-50 fill, primary border. Radius 8, padding 10.
/// Title 17sp bold + green discount badge; description 16sp; old price
/// (red, struck) over the price (18sp bold) on the right; optional footer
/// line right-aligned underneath.
class SubscriptionPlanCard extends StatelessWidget {
  const SubscriptionPlanCard({
    super.key,
    required this.plan,
    required this.selected,
    required this.onTap,
  });

  final SubscriptionPlan plan;
  final bool selected;
  final VoidCallback? onTap;

  static const Color featuredFill = ColorPalette.yellow50;
  static const Color featuredBorder = ColorPalette.warningAmber;
  static const Color selectedFill = ColorPalette.blue50;

  /// The footer line: [SubscriptionPlan.footerBn], or "সীমিত সময়ের জন্য" for a
  /// featured plan on discount.
  static String? footerFor(SubscriptionPlan plan, AppStrings strings) {
    final footer = plan.footerBn?.trim() ?? '';
    if (footer.isNotEmpty) return footer;
    if (plan.isFeatured && plan.originalPriceBdt != null) {
      return strings.subLimitedTime;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.maybeOf(context);
    final footer = footerFor(plan, strings);
    final Color fill = selected
        ? selectedFill
        : plan.isFeatured
            ? featuredFill
            : ColorPalette.surface;
    final Color border = selected
        ? ColorPalette.primary
        : plan.isFeatured
            ? featuredBorder
            : ColorPalette.gray200;

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: fill,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HkRadius.card),
          side: BorderSide(color: border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: HkSize.minTap),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _titleAndDescription()),
                      const SizedBox(width: 8),
                      _prices(),
                    ],
                  ),
                  if (footer != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      footer,
                      textAlign: TextAlign.right,
                      style: _style(16),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _titleAndDescription() {
    final badge = plan.badgeBn?.trim() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(plan.titleBn, style: _style(17, FontWeight.w700)),
            if (badge.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: ColorPalette.green600,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  badge,
                  style: _style(14, FontWeight.w400, ColorPalette.surface),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(plan.descriptionBn, style: _style(16)),
      ],
    );
  }

  Widget _prices() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (plan.originalPriceBdt != null)
          Text(
            formatTaka(plan.originalPriceBdt!),
            style: _style(14, FontWeight.w400, ColorPalette.danger).copyWith(
              decoration: TextDecoration.lineThrough,
              decorationColor: ColorPalette.danger,
            ),
          ),
        Text(formatTaka(plan.priceBdt), style: _style(18, FontWeight.w700)),
      ],
    );
  }
}

TextStyle _style(
  double size, [
  FontWeight weight = FontWeight.w400,
  Color color = ColorPalette.gray800,
]) =>
    GoogleFonts.notoSansBengali(
      fontSize: size,
      fontWeight: weight,
      color: color,
    );
