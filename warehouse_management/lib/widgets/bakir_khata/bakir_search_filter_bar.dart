import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/hk/hk.dart';

/// বাকির খাতা search row: [HkSearchField] with the inline ফিল্টার, and a
/// sort [HkIconButton] outside it (no bordered box).
class BakirSearchFilterBar extends StatelessWidget {
  final TextEditingController searchController;
  final VoidCallback onFilterTap;
  final VoidCallback onSortTap;
  final ValueChanged<String> onSearchChanged;
  final bool filterActive;

  const BakirSearchFilterBar({
    super.key,
    required this.searchController,
    required this.onFilterTap,
    required this.onSortTap,
    required this.onSearchChanged,
    this.filterActive = false,
  });

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.maybeOf(context);
    return ColoredBox(
      color: ColorPalette.canvas,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            HkSpace.screenMargin, HkSpace.gap, 0, HkSpace.gap),
        child: Row(
          children: [
            Expanded(
              child: HkSearchField(
                hint: strings.dueSearchHint,
                controller: searchController,
                onChanged: onSearchChanged,
                onFilter: onFilterTap,
                filterActive: filterActive,
              ),
            ),
            HkIconButton(
              icon: Icons.sort,
              iconSize: 26,
              color: ColorPalette.primary,
              tooltip: strings.dueSort,
              onPressed: onSortTap,
            ),
          ],
        ),
      ),
    );
  }
}

/// Sliver persistent header delegate for sticky search bar
class SearchBarDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  SearchBarDelegate({
    required this.child,
    this.height = 64,
  });

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return child;
  }

  @override
  bool shouldRebuild(covariant SearchBarDelegate oldDelegate) {
    return oldDelegate.height != height;
  }
}
