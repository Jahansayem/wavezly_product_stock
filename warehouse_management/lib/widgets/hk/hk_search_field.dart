import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/hk/hk_icon_button.dart';

/// Search box: 50dp tall, 1dp primary outline, radius 8, search icon on the
/// left. With [onFilter] it shows an inline "ফিল্টার" (divider + filter icon +
/// text) inside the field on the right. With [onBarcode] it shows a barcode
/// [HkIconButton] outside the field on the right.
class HkSearchField extends StatelessWidget {
  const HkSearchField({
    super.key,
    this.hint,
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.onFilter,
    this.onBarcode,
    this.filterActive = false,
  });

  final String? hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onFilter;
  final VoidCallback? onBarcode;

  /// Highlights the inline filter when a filter is applied.
  final bool filterActive;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.maybeOf(context);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(HkRadius.card),
      borderSide: const BorderSide(color: ColorPalette.primary, width: 1),
    );
    final field = SizedBox(
      height: HkSize.searchField,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        textInputAction: TextInputAction.search,
        style: HkText.body,
        textAlignVertical: TextAlignVertical.center,
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: ColorPalette.surface,
          hintText: hint ?? strings.hkSearch,
          hintStyle: HkText.body.copyWith(color: AppTheme.textSecondary),
          contentPadding: const EdgeInsets.symmetric(vertical: 0),
          prefixIcon: const Icon(Icons.search,
              size: 22, color: AppTheme.textSecondary,),
          suffixIcon: onFilter == null
              ? null
              : _InlineFilter(
                  label: strings.hkFilter,
                  active: filterActive,
                  onTap: onFilter!,
                ),
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(
            borderSide:
                const BorderSide(color: ColorPalette.primary, width: 1.5),
          ),
        ),
      ),
    );
    if (onBarcode == null) return field;
    return Row(
      children: [
        Expanded(child: field),
        const SizedBox(width: 4),
        HkIconButton(
          icon: Icons.qr_code_scanner,
          iconSize: 26,
          tooltip: strings.hkScanBarcode,
          onPressed: onBarcode,
        ),
      ],
    );
  }
}

class _InlineFilter extends StatelessWidget {
  const _InlineFilter({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? ColorPalette.primary : AppTheme.textPrimary;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.horizontal(
            right: Radius.circular(HkRadius.card),),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: HkSize.minTap),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 1, height: 26, color: ColorPalette.gray300),
              const SizedBox(width: 10),
              Icon(Icons.filter_alt_outlined, size: 20, color: color),
              const SizedBox(width: 4),
              Text(label, style: HkText.body.copyWith(color: color)),
              const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }
}
