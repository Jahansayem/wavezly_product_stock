import 'package:flutter/material.dart';
import 'package:wavezly/widgets/hk/hk_bottom_nav.dart';

/// App-wide bottom navigation: অনলাইন শপ / হোম / বাড়তি আয়.
///
/// Tab indexes match [MainNavigation]'s IndexedStack:
/// 0 = Online Shop, 1 = Home, 2 = Extra income (referral).
/// The visuals come from [HkBottomNav].
class MainBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const MainBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const _items = [
    HkBottomNavItem(icon: Icons.storefront_outlined, label: 'অনলাইন শপ'),
    HkBottomNavItem(icon: Icons.home_outlined, label: 'হোম'),
    HkBottomNavItem(icon: Icons.payments_outlined, label: 'বাড়তি আয়'),
  ];

  @override
  Widget build(BuildContext context) {
    return HkBottomNav(
      items: _items,
      currentIndex: currentIndex,
      onTap: onTap,
    );
  }
}
