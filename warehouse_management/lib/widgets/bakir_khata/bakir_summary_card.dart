import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';

/// বাকির খাতা summary: পাবো / দিবো boxes, the net sentence and the
/// "বাকির ইতিহাস" button. [netTotal] is `toReceive - toGive`
/// (see `DueTotals.net`), so the sentence always agrees with the boxes.
class BakirSummaryCard extends StatelessWidget {
  final double toReceive;
  final double toGive;
  final double netTotal;
  final VoidCallback onHistoryTap;

  const BakirSummaryCard({
    super.key,
    required this.toReceive,
    required this.toGive,
    required this.netTotal,
    required this.onHistoryTap,
  });

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.maybeOf(context);

    final String prefix;
    final Color netColor;
    if (netTotal > 0) {
      prefix = strings.dueNetReceive('');
      netColor = ColorPalette.danger;
    } else if (netTotal < 0) {
      prefix = strings.dueNetGive('');
      netColor = ColorPalette.success;
    } else {
      prefix = strings.dueNetZero('');
      netColor = AppTheme.textPrimary;
    }

    return Container(
      margin: const EdgeInsets.all(HkSpace.screenMargin),
      padding: const EdgeInsets.all(HkSpace.cardPadding),
      decoration: BoxDecoration(
        color: ColorPalette.surface,
        borderRadius: BorderRadius.circular(HkRadius.card),
        boxShadow: ColorPalette.cardShadow,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _AmountBox(
                  label: strings.dueReceive,
                  amount: toReceive,
                  color: ColorPalette.danger,
                  background: ColorPalette.bakirReceiveRed,
                  border: ColorPalette.bakirReceiveRedBorder,
                ),
              ),
              const SizedBox(width: HkSpace.gap),
              Expanded(
                child: _AmountBox(
                  label: strings.dueGive,
                  amount: toGive,
                  color: ColorPalette.success,
                  background: ColorPalette.bakirGiveGreen,
                  border: ColorPalette.bakirGiveGreenBorder,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text.rich(
            TextSpan(
              text: prefix,
              children: [
                TextSpan(
                  // Non-breaking space: the amount never wraps away from ৳.
                  text: formatTaka(netTotal.abs()).replaceAll(' ', '\u00A0'),
                  style: TextStyle(color: netColor),
                ),
              ],
            ),
            textAlign: TextAlign.center,
            style: HkText.body,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onHistoryTap,
            icon: const Icon(Icons.history, size: 20),
            label: Text(
              strings.dueHistory,
              style: HkText.body.copyWith(color: ColorPalette.primary),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: ColorPalette.primary,
              minimumSize: const Size(0, 42),
              tapTargetSize: MaterialTapTargetSize.padded,
              side: const BorderSide(color: ColorPalette.primary, width: 1),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(HkRadius.button),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AmountBox extends StatelessWidget {
  const _AmountBox({
    required this.label,
    required this.amount,
    required this.color,
    required this.background,
    required this.border,
  });

  final String label;
  final double amount;
  final Color color;
  final Color background;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: border, width: 1),
        borderRadius: BorderRadius.circular(HkRadius.card),
      ),
      child: Column(
        children: [
          Text(label, style: HkText.body.copyWith(color: color)),
          const SizedBox(height: 2),
          Text(
            formatTaka(amount),
            style: HkText.body.copyWith(fontSize: 16, color: color),
          ),
        ],
      ),
    );
  }
}
