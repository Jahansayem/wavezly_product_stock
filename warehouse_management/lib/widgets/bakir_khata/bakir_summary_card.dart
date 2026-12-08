import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';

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

  String _getNetResultText() {
    if (netTotal > 0) {
      return 'বাকী পাবো/দিবো হিসাবের পর সর্বমোট পাবো: ${NumberFormatter.formatCurrencyInt(netTotal)}';
    } else if (netTotal < 0) {
      return 'বাকী পাবো/দিবো হিসাবের পর সর্বমোট দিবো: ${NumberFormatter.formatCurrencyInt(netTotal.abs())}';
    } else {
      return 'বাকী পাবো/দিবো হিসাবের পর সর্বমোট: ${NumberFormatter.formatCurrencyInt(0.0)}';
    }
  }

  Color _getNetResultColor() {
    if (netTotal > 0) {
      return ColorPalette.bakirReceiveRedText;
    } else if (netTotal < 0) {
      return ColorPalette.bakirGiveGreenText;
    } else {
      return ColorPalette.gray600;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? ColorPalette.gray800 : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? ColorPalette.gray700 : ColorPalette.gray200,
          width: 1,
        ),
        boxShadow: [
          if (!isDark)
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 3,
              offset: const Offset(0, 1),
            ),
        ],
      ),
      child: Column(
        children: [
          // Two-box grid
          Row(
            children: [
              // পাবো (Receive) box
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? ColorPalette.bakirReceiveRedDark.withOpacity(0.3)
                        : ColorPalette.bakirReceiveRed,
                    border: Border.all(
                      color: isDark
                          ? ColorPalette.red600.withOpacity(0.5)
                          : ColorPalette.bakirReceiveRedBorder,
                      width: 1,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'পাবো',
                        style: GoogleFonts.hindSiliguri(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: ColorPalette.bakirReceiveRedText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        NumberFormatter.formatCurrencyInt(toReceive),
                        style: GoogleFonts.hindSiliguri(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: ColorPalette.bakirReceiveRedText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // দিবো (Give) box
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? ColorPalette.bakirGiveGreenDark.withOpacity(0.3)
                        : ColorPalette.bakirGiveGreen,
                    border: Border.all(
                      color: isDark
                          ? ColorPalette.green600.withOpacity(0.5)
                          : ColorPalette.bakirGiveGreenBorder,
                      width: 1,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'দিবো',
                        style: GoogleFonts.hindSiliguri(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: ColorPalette.bakirGiveGreenText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        NumberFormatter.formatCurrencyInt(toGive),
                        style: GoogleFonts.hindSiliguri(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: ColorPalette.bakirGiveGreenText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Net result text
          Text(
            _getNetResultText(),
            textAlign: TextAlign.center,
            style: GoogleFonts.hindSiliguri(
              fontSize: 12,
              color: isDark ? ColorPalette.gray400 : ColorPalette.gray600,
            ),
          ),
          const SizedBox(height: 16),
          // History button
          OutlinedButton.icon(
            onPressed: onHistoryTap,
            icon: const Icon(Icons.history, size: 16),
            label: Text(
              'বাকির ইতিহাস',
              style: GoogleFonts.hindSiliguri(
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: isDark
                  ? ColorPalette.blue100
                  : ColorPalette.blue600,
              side: BorderSide(
                color: isDark
                    ? ColorPalette.blue600.withOpacity(0.5)
                    : ColorPalette.blue600,
                width: 1,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
