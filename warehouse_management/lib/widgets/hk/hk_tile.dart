import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/utils/color_palette.dart';

/// [HkTile] background style.
enum HkTileStyle {
  /// No background: for the grids inside an [HkSectionCard].
  plain,

  /// White card + soft shadow on the grey canvas, radius 8: for the
  /// কেনা/বেচা and expense-category grids.
  filled,
}

/// A grid tile: icon above a label (14sp regular, at most 2 lines with
/// ellipsis), about 99x77dp of tap area.
///
/// [icon] is a widget slot so the illustrated `HkIcon` (F3b) drops in;
/// until then pass an `Icon` drawn at [iconSize] (32–36dp).
class HkTile extends StatelessWidget {
  const HkTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.style = HkTileStyle.plain,
    this.iconSize = HkTile.defaultIconSize,
  });

  final Widget icon;
  final String label;
  final VoidCallback? onTap;
  final HkTileStyle style;

  /// Box the [icon] is centred in; pass the same size to the icon itself.
  /// কেনা/বেচা use 28.
  final double iconSize;

  /// Drawn icon size for section-grid tiles (32–36dp).
  static const double defaultIconSize = 34;
  static const double width = 99;
  static const double height = 77;

  /// Tile height for [scaler]: [base] at 1.0x; at a larger system font,
  /// tall enough for the icon plus two label lines, so labels are never cut.
  static double heightFor(
    TextScaler scaler, {
    double base = height,
    double iconSize = defaultIconSize,
  }) {
    final line = scaler.scale(14) * 1.15;
    if (line <= 14 * 1.15) return base;
    // 2+2 padding, icon, 4 gap, 2 label lines, 2 slack.
    final needed = 4 + iconSize + 4 + 2 * line + 2;
    return needed > base ? needed : base;
  }

  @override
  Widget build(BuildContext context) {
    final filled = style == HkTileStyle.filled;
    final radius = BorderRadius.circular(HkRadius.card);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: height),
        decoration: filled
            ? BoxDecoration(
                color: ColorPalette.surface,
                borderRadius: radius,
                boxShadow: ColorPalette.cardShadow,
              )
            : null,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Padding(
              // 2dp vertical: icon + two label lines fit the 77dp pitch.
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: iconSize,
                    child: Center(child: icon),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: HkText.tileLabel.copyWith(height: 1.15),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
