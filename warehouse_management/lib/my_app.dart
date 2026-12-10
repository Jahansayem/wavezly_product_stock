import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:wavezly/localization/app_locale_controller.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/screens/splash/shopstock_splash.dart';
import 'package:wavezly/services/app_lock_service.dart';
import 'package:wavezly/services/currency_settings.dart';
import 'package:wavezly/utils/color_palette.dart';

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  // Global navigator key for deep linking
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  // Rebuild on language or দশমিক পয়েন্ট changes.
  final Listenable _appSettings = Listenable.merge([
    AppLocaleController.instance,
    CurrencySettings.decimals,
  ]);

  @override
  void initState() {
    super.initState();
    AppLockService.instance.navigatorKey = MyApp.navigatorKey;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        AppLockService.instance.onPaused();
        break;
      case AppLifecycleState.resumed:
        AppLockService.instance.onResumed();
        break;
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);

    return AnimatedBuilder(
      animation: _appSettings,
      builder: (context, _) {
        return MaterialApp(
          navigatorKey: MyApp.navigatorKey,
          debugShowCheckedModeBanner: false,
          onGenerateTitle: (context) => AppStrings.of(context).appTitle,
          locale: AppLocaleController.instance.locale,
          supportedLocales: AppLocaleController.supportedLocales,
          localizationsDelegates: const [
            AppStrings.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: ThemeData(
            colorScheme: ColorScheme.fromSwatch()
                .copyWith(secondary: ColorPalette.white),
            // Floating by default so snackbars do not sit on bottom bars.
            snackBarTheme: const SnackBarThemeData(
              behavior: SnackBarBehavior.floating,
            ),
          ),
          home: const ShopStockSplash(),
        );
      },
    );
  }
}
