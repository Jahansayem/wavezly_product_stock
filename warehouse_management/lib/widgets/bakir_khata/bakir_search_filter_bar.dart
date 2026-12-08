import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/utils/color_palette.dart';

class BakirSearchFilterBar extends StatelessWidget {
  final TextEditingController searchController;
  final VoidCallback onFilterTap;
  final VoidCallback onSortTap;
  final ValueChanged<String> onSearchChanged;

  const BakirSearchFilterBar({
    super.key,
    required this.searchController,
    required this.onFilterTap,
    required this.onSortTap,
    required this.onSearchChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      color: isDark ? ColorPalette.gray900 : ColorPalette.gray100,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          // Search input with filter button
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? ColorPalette.gray800 : Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isDark ? ColorPalette.gray600 : ColorPalette.gray300,
                  width: 1,
                ),
                boxShadow: [
                  if (!isDark)
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 2,
                      offset: const Offset(0, 1),
                    ),
                ],
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.search,
                    size: 20,
                    color: isDark ? ColorPalette.gray400 : ColorPalette.gray400,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: searchController,
                      onChanged: onSearchChanged,
                      style: GoogleFonts.hindSiliguri(
                        fontSize: 14,
                        color: isDark ? ColorPalette.gray100 : ColorPalette.gray900,
                      ),
                      decoration: InputDecoration(
                        hintText: 'খুঁজুন (নাম,মোবাইল)',
                        hintStyle: GoogleFonts.hindSiliguri(
                          fontSize: 14,
                          color: isDark ? ColorPalette.gray500 : ColorPalette.gray400,
                        ),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        isDense: true,
                      ),
                    ),
                  ),
                  // Vertical divider
                  Container(
                    width: 1,
                    height: 24,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    color: isDark ? ColorPalette.gray600 : ColorPalette.gray300,
                  ),
                  // Filter button
                  InkWell(
                    onTap: onFilterTap,
                    borderRadius: BorderRadius.circular(4),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.tune,
                            size: 20,
                            color: isDark ? ColorPalette.gray300 : ColorPalette.gray600,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'ফিল্টার',
                            style: GoogleFonts.hindSiliguri(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: isDark ? ColorPalette.gray300 : ColorPalette.gray600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Sort button
          Container(
            decoration: BoxDecoration(
              color: isDark ? ColorPalette.gray800 : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isDark ? ColorPalette.gray600 : ColorPalette.gray300,
                width: 1,
              ),
              boxShadow: [
                if (!isDark)
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 2,
                    offset: const Offset(0, 1),
                  ),
              ],
            ),
            child: IconButton(
              onPressed: onSortTap,
              icon: Icon(
                Icons.sort,
                size: 20,
                color: isDark
                    ? ColorPalette.blue100
                    : ColorPalette.blue600,
              ),
              padding: const EdgeInsets.all(10),
              constraints: const BoxConstraints(),
            ),
          ),
        ],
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
