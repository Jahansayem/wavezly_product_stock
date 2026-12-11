import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wavezly/screens/extra_income/extra_income_screen.dart';
import 'package:wavezly/screens/home_dashboard_screen.dart';
import 'package:wavezly/screens/online_shop/online_shop_dashboard.dart';
import 'package:wavezly/services/app_lock_service.dart';
import 'package:wavezly/services/bootstrap_cache.dart';
import 'package:wavezly/services/dashboard_service.dart';
import 'package:wavezly/widgets/hk/hk_app_bar.dart';
import 'package:wavezly/widgets/home/home_header_bar.dart';
import 'package:wavezly/widgets/main_bottom_nav_bar.dart';

/// Main navigation with 3-tab structure:
/// - Index 0: Online Shop dashboard (অনলাইন শপ)
/// - Index 1: Home Dashboard (হোম) - default
/// - Index 2: Extra income / referral (বাড়তি আয়)
///
/// Buy (কেনা) and sell (বেচা) are the two big cards on Home.
class MainNavigation extends StatefulWidget {
  final String? initialShopName;

  const MainNavigation({Key? key, this.initialShopName}) : super(key: key);

  @override
  _MainNavigationState createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 1; // Start with Home (center)
  DateTime? _lastBackPressTime;
  int _onlineShopRefreshToken = 0; // Reloads the shop figures on tab entry
  DashboardSummary? _initialSummary;
  int _homeRefreshToken = 0; // Reloads Home after a backup
  final GlobalKey<HomeHeaderBarState> _headerKey =
      GlobalKey<HomeHeaderBarState>();

  @override
  void initState() {
    super.initState();
    // Only consume bootstrap cache if no initial summary was provided
    // This prevents race conditions and ensures single consumption
    if (widget.initialShopName != null) {
      // Initial shop name provided - bootstrap summary already used by AuthWrapper
      // Try to peek and consume if available, but don't rely on it
      _initialSummary = BootstrapCache().consumePreloadedSummary();
    } else {
      // No initial data - consume bootstrap cache
      _initialSummary = BootstrapCache().consumePreloadedSummary();
    }
    // এ্যাপ লক on a cold start: ask for the PIN once the shell is on screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppLockService.instance.requireUnlockIfEnabled();
    });
  }

  void _onNavTap(int index) {
    setState(() {
      if (index == 0 && _currentIndex != 0) _onlineShopRefreshToken++;
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        // If not on Home tab, switch to Home
        if (_currentIndex != 1) {
          _onNavTap(1);
          return;
        }

        // On Home tab: double-back-to-close
        final now = DateTime.now();
        if (_lastBackPressTime != null &&
            now.difference(_lastBackPressTime!) < const Duration(seconds: 2)) {
          SystemNavigator.pop();
          return;
        }
        _lastBackPressTime = now;
        // Floating: the Scaffold places it above the bottom nav bar, so the
        // tabs stay tappable while it is visible.
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              behavior: SnackBarBehavior.floating,
              margin: EdgeInsets.fromLTRB(16, 0, 16, 16),
              duration: Duration(seconds: 2),
              content: Text('বের হতে আবার ব্যাক চাপুন'),
            ),
          );
      },
      child: Scaffold(
        // One header on all three tabs, as in the reference layout.
        // The header grows with the system font size (see heightFor).
        appBar: PreferredSize(
          preferredSize: Size.fromHeight(
            HkHomeHeader.heightFor(MediaQuery.textScalerOf(context)),
          ),
          child: HomeHeaderBar(
            key: _headerKey,
            initialShopName:
                widget.initialShopName ?? _initialSummary?.shopName,
            onBackupCompleted: () => setState(() => _homeRefreshToken++),
          ),
        ),
        body: IndexedStack(
          index: _currentIndex,
          children: [
            // Index 0: Online Shop (অনলাইন শপ)
            OnlineShopDashboard(
              refreshToken: _onlineShopRefreshToken,
              initialShopName:
                  widget.initialShopName ?? _initialSummary?.shopName,
            ),
            // Index 1: Home Dashboard (হোম)
            HomeDashboardScreen(
              initialSummary: _initialSummary,
              initialShopName: widget.initialShopName,
              refreshToken: _homeRefreshToken,
              onNavTap: _onNavTap,
              onBackupRequested: () => _headerKey.currentState?.backup(),
            ),
            // Index 2: Extra income / referral (বাড়তি আয়)
            const ExtraIncomeScreen(),
          ],
        ),
        bottomNavigationBar: MainBottomNavBar(
          currentIndex: _currentIndex,
          onTap: _onNavTap,
        ),
      ),
    );
  }
}
