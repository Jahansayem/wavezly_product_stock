import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Asks before moving a record to the recycle bin. [what] names the record,
/// for example 'এই পণ্যটি'. Returns true when the user confirms.
Future<bool> confirmMoveToRecycleBin(
  BuildContext context, {
  String what = 'এটি',
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        'মুছে ফেলবেন?',
        style: GoogleFonts.notoSansBengali(fontWeight: FontWeight.w700),
      ),
      content: Text(
        '$what রিসাইকেল বিনে যাবে, ৩০ দিনের মধ্যে ফিরিয়ে আনা যাবে।',
        style: GoogleFonts.notoSansBengali(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text('না', style: GoogleFonts.notoSansBengali()),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(
            'মুছে ফেলুন',
            style: GoogleFonts.notoSansBengali(
              color: const Color(0xFFDC2626),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
  return confirmed == true;
}
