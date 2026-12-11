import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';

/// One cart line whose sale quantity is more than the stock on hand.
class OversellLine {
  final String productName;
  final int stock;
  final int quantity;

  const OversellLine({
    required this.productName,
    required this.stock,
    required this.quantity,
  });
}

String _bn(int value) => NumberFormatter.englishToBengali(value.toString());

/// Warns that the sale exceeds stock and asks whether to continue.
/// Returns true when the user chooses to sell anyway. Overselling stays
/// allowed (stock may go negative); this only makes it a deliberate choice.
Future<bool> confirmOversell(
  BuildContext context,
  List<OversellLine> lines,
) async {
  if (lines.isEmpty) return true;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: ColorPalette.red500),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'স্টকের চেয়ে বেশি বিক্রি',
              style: GoogleFonts.notoSansBengali(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '${line.productName}: স্টকে আছে ${_bn(line.stock)}টি, '
                  'বিক্রি করছেন ${_bn(line.quantity)}টি',
                  style: GoogleFonts.notoSansBengali(fontSize: 14),
                ),
              ),
            const SizedBox(height: 4),
            Text(
              'চালিয়ে গেলে স্টক মাইনাসে চলে যাবে। তবুও চালিয়ে যাবেন?',
              style: GoogleFonts.notoSansBengali(
                fontSize: 13,
                color: ColorPalette.gray500,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(
            'বাতিল',
            style: GoogleFonts.notoSansBengali(color: ColorPalette.gray500),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(
            'তবুও বিক্রি করুন',
            style: GoogleFonts.notoSansBengali(
              color: ColorPalette.red500,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );

  return confirmed ?? false;
}
