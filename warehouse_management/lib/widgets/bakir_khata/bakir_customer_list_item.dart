import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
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

  String _roleText(AppStrings strings) {
    switch (customer.customerType.toLowerCase()) {
      case 'supplier':
        return strings.dueRoleSupplier;
      case 'employee':
        return strings.dueRoleEmployee;
      case 'customer':
      case '':
        return strings.dueRoleCustomer;
      default:
        return customer.customerType;
    }
  }

  /// পাবো (owes the shop) red, দিবো (shop owes) green.
  Color _amountColor() {
    if (customer.totalDue > 0) return ColorPalette.danger;
    if (customer.totalDue < 0) return ColorPalette.success;
    return AppTheme.textSecondary;
  }

  /// "২৬ জানু ২০২৬ পর্যন্ত"
  String _dateLine(AppStrings strings) {
    final date = customer.lastTransactionDate;
    if (date == null) return strings.dueNoTransactions;
    final dateStr = NumberFormatter.formatBanglaDate(date);
    final year = NumberFormatter.formatIntToBengali(date.year);
    return strings.dueUntil('$dateStr $year');
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.maybeOf(context);
    final secondary = HkText.body.copyWith(
      fontSize: 12,
      color: AppTheme.textSecondary,
    );

    return Container(
      margin: const EdgeInsets.symmetric(
          horizontal: HkSpace.screenMargin, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(HkRadius.card),
        boxShadow: ColorPalette.cardShadow,
      ),
      child: Material(
        color: ColorPalette.surface,
        borderRadius: BorderRadius.circular(HkRadius.card),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(HkSpace.cardPadding),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: _getAvatarColor(),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _getBanglaInitial(customer.name ?? ''),
                    style: HkText.body.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        customer.name ?? '',
                        style: HkText.body.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if ((customer.phone ?? '').isNotEmpty)
                            customer.phone!,
                          if (customer.lastTransactionDate != null)
                            _dateLine(strings),
                        ].join(' • '),
                        style: secondary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: HkSpace.gap),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatTaka(customer.totalDue.abs()),
                      style: HkText.body.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: _amountColor(),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(_roleText(strings), style: secondary),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
