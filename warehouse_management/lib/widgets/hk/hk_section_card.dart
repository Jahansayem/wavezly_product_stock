import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/hk/hk_tile.dart';

/// White card (radius 8) with a 31dp header strip (title 16sp regular and a
/// divider) and a 4-column grid of [HkTile]s at a 77dp row pitch.
class HkSectionCard extends StatelessWidget {
  const HkSectionCard({
    super.key,
    required this.title,
    required this.tiles,
    this.trailing,
  });

  final String title;
  final List<HkTile> tiles;

  /// Optional widget at the right of the header (e.g. "সব দেখুন").
  final Widget? trailing;

  static const double headerHeight = 31;
  static const int columns = 4;
  static const double rowPitch = 77;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ColorPalette.surface,
        borderRadius: BorderRadius.circular(HkRadius.card),
        boxShadow: ColorPalette.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: headerHeight,
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: HkSpace.cardPadding),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HkText.stat,
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
            ),
          ),
          const Divider(height: 1, thickness: 1, color: ColorPalette.gray200),
          GridView(
            shrinkWrap: true,
            primary: false,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 4),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              // rowPitch (77dp) at 1.0x, taller at larger system fonts.
              mainAxisExtent:
                  HkTile.heightFor(MediaQuery.textScalerOf(context)),
            ),
            children: tiles,
          ),
        ],
      ),
    );
  }
}
