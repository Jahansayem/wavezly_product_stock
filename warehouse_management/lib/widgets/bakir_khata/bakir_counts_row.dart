import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';

/// "কাস্টমার (n) / সাপ্লায়ার (n) / কর্মচারী (n)" with the পাবো / দিবো legend.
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
    final strings = AppStrings.maybeOf(context);
    final style = HkText.body.copyWith(fontSize: 13);
    String n(int v) => NumberFormatter.formatIntToBengali(v);

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: HkSpace.screenMargin, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              strings.dueCountsLine(
                  n(customerCount), n(supplierCount), n(employeeCount)),
              style: style,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: strings.dueReceive,
                  style: const TextStyle(color: ColorPalette.danger),
                ),
                const TextSpan(
                  text: ' / ',
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
                TextSpan(
                  text: strings.dueGive,
                  style: const TextStyle(color: ColorPalette.success),
                ),
              ],
            ),
            style: style,
          ),
        ],
      ),
    );
  }
}
