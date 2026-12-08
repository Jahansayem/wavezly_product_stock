import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';

class BakirCountsRow extends StatelessWidget {
  final int customerCount;
  final int supplierCount;
  final int employeeCount;
  final int receivableCount;
  final int payableCount;

  const BakirCountsRow({
    super.key,
    required this.customerCount,
    required this.supplierCount,
    required this.employeeCount,
    required this.receivableCount,
    required this.payableCount,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Left side: Type counts
          Expanded(
            child: Text(
              'কাস্টমার (${NumberFormatter.formatIntToBengali(customerCount)}) / '
              'সাপ্লায়ার (${NumberFormatter.formatIntToBengali(supplierCount)}) / '
              'কর্মচারী (${NumberFormatter.formatIntToBengali(employeeCount)})',
              style: GoogleFonts.hindSiliguri(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: isDark ? ColorPalette.gray400 : ColorPalette.gray500,
              ),
            ),
          ),
          // Right side: পাবো/দিবো labels
          Row(
            children: [
              Text(
                'পাবো',
                style: GoogleFonts.hindSiliguri(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ColorPalette.bakirReceiveRedText,
                ),
              ),
              Text(
                ' / ',
                style: GoogleFonts.hindSiliguri(
                  fontSize: 12,
                  color: isDark ? ColorPalette.gray400 : ColorPalette.gray500,
                ),
              ),
              Text(
                'দিবো',
                style: GoogleFonts.hindSiliguri(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ColorPalette.bakirGiveGreenText,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
