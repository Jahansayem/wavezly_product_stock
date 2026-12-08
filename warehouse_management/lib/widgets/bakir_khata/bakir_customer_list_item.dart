import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/models/customer.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';

class BakirCustomerListItem extends StatelessWidget {
  final Customer customer;
  final VoidCallback onTap;

  const BakirCustomerListItem({
    super.key,
    required this.customer,
    required this.onTap,
  });

  /// Extract first Bangla character from name, fallback to English
  String _getBanglaInitial(String name) {
    if (name.isEmpty) return '?';

    // Try to find first Bangla character (Unicode range U+0980 to U+09FF)
    final banglaRegex = RegExp(r'[\u0980-\u09FF]');
    final match = banglaRegex.firstMatch(name);

    if (match != null) {
      return match.group(0)!;
    }

    // Fallback to first English character
    return name[0].toUpperCase();
  }

  /// Get avatar color from customer or generate hash-based color
  Color _getAvatarColor() {
    if (customer.avatarColor != null && customer.avatarColor!.isNotEmpty) {
      try {
        final colorString = customer.avatarColor!.replaceFirst('#', '');
        return Color(int.parse('0xFF$colorString'));
      } catch (e) {
        // Fall through to hash-based color
      }
    }

    // Hash-based color generation from name
    final colors = [
      ColorPalette.blue600,
      ColorPalette.green600,
      ColorPalette.amber600,
      ColorPalette.rose600,
      ColorPalette.indigo600,
      ColorPalette.purple600,
      ColorPalette.teal600,
      ColorPalette.orange600,
    ];

    final hash = (customer.name ?? '').hashCode.abs();
    return colors[hash % colors.length];
  }

  /// Get role text in Bengali
  String _getRoleBanglaText() {
    switch (customer.customerType?.toLowerCase()) {
      case 'customer':
        return 'কাস্টমার';
      case 'supplier':
        return 'সাপ্লায়ার';
      case 'employee':
        return 'কর্মচারী';
      default:
        return customer.customerType ?? 'কাস্টমার';
    }
  }

  /// Get role badge color based on customer type
  Color _getRoleBadgeColor(bool isDark) {
    switch (customer.customerType?.toLowerCase()) {
      case 'customer':
        return ColorPalette.blue600;
      case 'supplier':
        return ColorPalette.orange600;
      case 'employee':
        return ColorPalette.purple600;
      default:
        return isDark ? ColorPalette.gray500 : ColorPalette.gray600;
    }
  }

  /// Get amount color based on receivable/payable
  Color _getAmountColor() {
    if (customer.totalDue > 0) {
      return ColorPalette.bakirReceiveRedText; // পাবো (Receivable)
    } else if (customer.totalDue < 0) {
      return ColorPalette.bakirGiveGreenText; // দিবো (Payable)
    } else {
      return ColorPalette.gray500;
    }
  }

  /// Format date line: "26 Jan 2026 পর্যন্ত"
  String _getDateLine() {
    if (customer.lastTransactionDate != null) {
      final dateStr = NumberFormatter.formatBanglaDate(customer.lastTransactionDate!);
      final year = NumberFormatter.formatIntToBengali(customer.lastTransactionDate!.year);
      return '$dateStr $year পর্যন্ত';
    }
    return 'কোনো লেনদেন নেই';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final avatarColor = _getAvatarColor();
    final initial = _getBanglaInitial(customer.name ?? '');

    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        padding: const EdgeInsets.all(12),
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
        child: Row(
          children: [
            // Avatar with Bangla initial
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: avatarColor,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                initial,
                style: GoogleFonts.hindSiliguri(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Name, phone, date
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    customer.name ?? 'Unknown',
                    style: GoogleFonts.hindSiliguri(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : ColorPalette.gray900,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(
                        customer.phone ?? 'No phone',
                        style: GoogleFonts.hindSiliguri(
                          fontSize: 12,
                          color: isDark ? ColorPalette.gray400 : ColorPalette.gray500,
                        ),
                      ),
                      if (customer.lastTransactionDate != null) ...[
                        Text(
                          ' • ',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? ColorPalette.gray400 : ColorPalette.gray500,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            _getDateLine(),
                            style: GoogleFonts.hindSiliguri(
                              fontSize: 10,
                              color: isDark ? ColorPalette.gray500 : ColorPalette.gray400,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            // Amount and role badge
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  NumberFormatter.formatCurrencyInt(customer.totalDue.abs()),
                  style: GoogleFonts.hindSiliguri(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: _getAmountColor(),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _getRoleBanglaText(),
                  style: GoogleFonts.hindSiliguri(
                    fontSize: 12,
                    color: isDark ? ColorPalette.gray400 : ColorPalette.gray500,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
