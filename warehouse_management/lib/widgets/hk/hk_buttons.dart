import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/utils/color_palette.dart';

/// Colour of an [HkPrimaryButton] / [HkOutlinedButton].
enum HkButtonVariant { primary, success, danger }

extension on HkButtonVariant {
  Color get color => switch (this) {
        HkButtonVariant.primary => ColorPalette.primary,
        HkButtonVariant.success => ColorPalette.success,
        HkButtonVariant.danger => ColorPalette.danger,
      };
}

/// Filled button: 48dp tall, radius 8, full width (the parent provides the
/// 8dp screen margin), optional leading [icon].
class HkPrimaryButton extends StatelessWidget {
  const HkPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.variant = HkButtonVariant.primary,
    this.textStyle,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Icon drawn after the label, e.g. a chevron for "… ›".
  final IconData? trailingIcon;
  final HkButtonVariant variant;

  /// Overrides the label style (default [HkText.button] at 16sp).
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(
      backgroundColor: variant.color,
      foregroundColor: ColorPalette.surface,
      disabledBackgroundColor: variant.color.withValues(alpha: 0.4),
      disabledForegroundColor: ColorPalette.surface,
      minimumSize: const Size.fromHeight(HkSize.button),
      fixedSize: const Size.fromHeight(HkSize.button),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(HkRadius.button),
      ),
      textStyle: textStyle ?? HkText.button.copyWith(fontSize: 16),
      elevation: 0,
    );
    final text = _label(label, trailingIcon);
    return SizedBox(
      width: double.infinity,
      height: HkSize.button,
      child: icon == null
          ? FilledButton(onPressed: onPressed, style: style, child: text)
          : FilledButton.icon(
              onPressed: onPressed,
              style: style,
              icon: Icon(icon, size: 22),
              label: text,
            ),
    );
  }
}

/// Outlined button: same size as [HkPrimaryButton], white fill, 1dp border
/// and text in the [variant] colour.
class HkOutlinedButton extends StatelessWidget {
  const HkOutlinedButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.variant = HkButtonVariant.primary,
    this.textStyle,
    this.dense = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Icon drawn after the label, e.g. a chevron for "… ›".
  final IconData? trailingIcon;
  final HkButtonVariant variant;

  /// Overrides the label style (default [HkText.button] at 16sp).
  final TextStyle? textStyle;

  /// Draws the button [HkSize.denseButton] tall; the tap area stays
  /// [HkSize.minTap].
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final drawnHeight = dense ? HkSize.denseButton : HkSize.button;
    final style = OutlinedButton.styleFrom(
      backgroundColor: ColorPalette.surface,
      foregroundColor: variant.color,
      side: BorderSide(color: variant.color),
      minimumSize: Size.fromHeight(drawnHeight),
      fixedSize: Size.fromHeight(drawnHeight),
      tapTargetSize: MaterialTapTargetSize.padded,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(HkRadius.button),
      ),
      textStyle: textStyle ?? HkText.button.copyWith(fontSize: 16),
    );
    final text = _label(label, trailingIcon);
    // Dense: no fixed height, so the padded tap target (48dp) wraps the
    // 32dp drawn button.
    return SizedBox(
      width: double.infinity,
      height: dense ? null : HkSize.button,
      child: icon == null
          ? OutlinedButton(onPressed: onPressed, style: style, child: text)
          : OutlinedButton.icon(
              onPressed: onPressed,
              style: style,
              icon: Icon(icon, size: 22),
              label: text,
            ),
    );
  }
}

/// Label text, followed by [trailingIcon] when one is given. At a large
/// system font a long label shrinks to fit instead of ending in "…".
Widget _label(String label, IconData? trailingIcon) {
  final text = FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(label, maxLines: 1),
  );
  if (trailingIcon == null) return text;
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(child: text),
      const SizedBox(width: 6),
      Icon(trailingIcon, size: 22),
    ],
  );
}
