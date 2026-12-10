import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/utils/color_palette.dart';

/// One cell of [HkBottomNav].
class HkBottomNavItem {
  const HkBottomNavItem({required this.icon, required this.label});

  /// Outline icon, drawn 25dp.
  final IconData icon;
  final String label;
}

/// Bottom navigation: equal cells. The selected cell gets a light amber
/// background (#FEF3C7) over the whole cell and a 2dp #F59F0B top line, with
/// a dark label; the others are grey. Icons are drawn 25dp, labels 14sp
/// regular. Navigation logic stays with the caller ([onTap]).
class HkBottomNav extends StatelessWidget {
  const HkBottomNav({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  final List<HkBottomNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  static const double cellHeight = 60;
  static const double iconSize = 25;
  static const Color selectedBackground = ColorPalette.amber100;
  static const Color selectedLine = ColorPalette.appBarEnd;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ColorPalette.surface,
      elevation: 8,
      shadowColor: const Color(0x33000000),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: cellHeight,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _Cell(
                    key: ValueKey('hk-nav-$i'),
                    item: items[i],
                    selected: i == currentIndex,
                    onTap: () => onTap(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    super.key,
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final HkBottomNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppTheme.textPrimary : ColorPalette.gray500;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: selected
                ? HkBottomNav.selectedBackground
                : ColorPalette.surface,
            border: Border(
              top: BorderSide(
                width: 2,
                color: selected
                    ? HkBottomNav.selectedLine
                    : ColorPalette.surface,
              ),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(item.icon, size: HkBottomNav.iconSize, color: color),
              const SizedBox(height: 2),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: HkText.body.copyWith(color: color, height: 1.2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
