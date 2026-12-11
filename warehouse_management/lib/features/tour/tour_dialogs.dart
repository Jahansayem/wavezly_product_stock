import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/features/tour/tour_step.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/widgets/hk/hk_icon.dart';

/// A tour's intro: illustration, bold title, one grey line, "বাতিল করুন"
/// and the start button, and a red ⊗ close. Returns true to start.
Future<bool> showTourIntro(BuildContext context, TourDefinition tour) async {
  final start = await showDialog<bool>(
    context: context,
    builder: (_) => TourIntroDialog(tour: tour),
  );
  return start ?? false;
}

class TourIntroDialog extends StatelessWidget {
  const TourIntroDialog({super.key, required this.tour});

  final TourDefinition tour;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.maybeOf(context);
    return Dialog(
      backgroundColor: ColorPalette.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 32, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                HkIcon(tour.icon, size: 96),
                const SizedBox(height: 16),
                Text(
                  tour.title,
                  textAlign: TextAlign.center,
                  style: HkText.title.copyWith(fontSize: 22),
                ),
                const SizedBox(height: 8),
                Text(
                  tour.description,
                  textAlign: TextAlign.center,
                  style: HkText.body.copyWith(color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: HkOutlinedButton(
                        label: s.tourCancel,
                        onPressed: () => Navigator.pop(context, false),
                      ),
                    ),
                    const SizedBox(width: HkSpace.gap),
                    Expanded(
                      child: HkPrimaryButton(
                        label: tour.startLabel,
                        onPressed: () => Navigator.pop(context, true),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: IconButton(
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: () => Navigator.pop(context, false),
              icon: const Icon(
                Icons.highlight_off,
                color: ColorPalette.danger,
                size: 28,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "ট্রেনিং বন্ধ করবেন?" Returns true to leave the tour.
Future<bool> showTourExitConfirm(BuildContext context) async {
  final s = AppStrings.maybeOf(context);
  final leave = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(s.tourExitTitle, style: HkText.title),
      content: Text(s.tourExitBody, style: HkText.body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(s.tourExitStay),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(foregroundColor: ColorPalette.danger),
          child: Text(s.tourExitLeave),
        ),
      ],
    ),
  );
  return leave ?? false;
}

/// The practice "success" sheet: [message], optional [details] (e.g. the
/// receipt preview), "nothing was saved", আরও শিখুন / শেষ করুন.
Future<void> showPracticeResultSheet(
  BuildContext context,
  String message, {
  Widget? details,
}) {
  final s = AppStrings.maybeOf(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: ColorPalette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.check_circle,
              size: 64,
              color: ColorPalette.success,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: HkText.title,
            ),
            const SizedBox(height: 4),
            Text(
              s.tourNothingSaved,
              textAlign: TextAlign.center,
              style: HkText.body.copyWith(color: AppTheme.textSecondary),
            ),
            if (details != null) ...[
              const SizedBox(height: 16),
              details,
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: HkOutlinedButton(
                    label: s.tourLearnMore,
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ),
                const SizedBox(width: HkSpace.gap),
                Expanded(
                  child: HkPrimaryButton(
                    label: s.tourFinish,
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Receipt preview for the practice sale: one row per item and the total.
class PracticeReceiptPreview extends StatelessWidget {
  const PracticeReceiptPreview({
    super.key,
    required this.lines,
    required this.total,
  });

  /// (name, quantity, unit price).
  final List<(String, int, double)> lines;
  final double total;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.maybeOf(context);
    final bold = HkText.body.copyWith(fontWeight: FontWeight.w700);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ColorPalette.canvas,
        borderRadius: BorderRadius.circular(HkRadius.card),
      ),
      child: Padding(
        padding: const EdgeInsets.all(HkSpace.cardPadding),
        child: Column(
          children: [
            for (final (name, qty, price) in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$name × ${NumberFormatter.formatIntToBengali(qty)}',
                        style: HkText.body,
                      ),
                    ),
                    Text(formatTaka(qty * price), style: HkText.body),
                  ],
                ),
              ),
            const Divider(),
            Row(
              children: [
                Expanded(child: Text(s.tourReceiptTotal, style: bold)),
                Text(formatTaka(total), style: bold),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
