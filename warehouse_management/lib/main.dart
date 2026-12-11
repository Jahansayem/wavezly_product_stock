import 'package:flutter/foundation.dart' show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:wavezly/config/database_config.dart';
import 'package:wavezly/localization/app_locale_controller.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/services/app_lock_service.dart';
import 'package:wavezly/services/billing_access_service.dart';
import 'package:wavezly/services/business_profile_service.dart';
import 'package:wavezly/services/currency_settings.dart';
import 'package:wavezly/services/printer_settings.dart';
import 'package:wavezly/services/permission_service.dart';
import 'package:wavezly/services/notification_service.dart';
import 'package:wavezly/sync/connectivity_service.dart';
import 'package:wavezly/sync/sync_service.dart';
import 'package:wavezly/my_app.dart';
import 'package:wavezly/screens/online_shop/order_detail_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Phone-portrait only (also locked in AndroidManifest.xml).
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  // Illustrated icons (assets/icons/hk/) are Microsoft Fluent Emoji, MIT.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      const ['Fluent Emoji (Microsoft)'],
      await rootBundle.loadString('assets/icons/hk/LICENSE.txt'),
    );
  });

  // Initialize date formatting for intl package
  await initializeDateFormatting('en', null);
  await initializeDateFormatting('bn', null);

  // Initialize SQLite database FIRST (for offline support)
  // The active shop decides which local database file opens.
  await BusinessProfileService.instance.initialize();
  print('Initializing local database...');
  await DatabaseConfig.initialize();
  await CurrencySettings.initialize();
  await PrinterSettings.initialize();
  await AppLockService.instance.initialize();

  // Initialize Supabase
  print('Initializing Supabase...');
  await SupabaseConfig.initialize();

  print('Initializing billing access cache...');
  await BillingAccessService.instance.initialize();
  await PermissionService.instance.initialize();

  // Initialize persisted app language
  await AppLocaleController.instance.initialize();

  // Initialize OneSignal push notifications
  print('Initializing OneSignal...');
  await NotificationService.initialize();

  // Setup notification click handler
  OneSignal.Notifications.addClickListener((event) {
    final data = event.notification.additionalData;
    if (data == null) return;

    // Navigation will be handled by MyApp's global navigator key
    if (data['type'] == 'stock_alert') {
      // Navigate to product details
      final productId = data['product_id'];
      // TODO: Implement navigation to ProductDetailsPage
      print('Stock alert clicked for product: $productId');
    } else if (data['type'] == 'online_order') {
      final orderId = data['order_id'];
      if (orderId is String && orderId.isNotEmpty) {
        MyApp.navigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (_) => OrderDetailScreen(orderId: orderId),
          ),
        );
      }
    } else if (data['type'] == 'announcement') {
      // Navigate to notifications screen
      // TODO: Implement navigation to NotificationsScreen
      print('Announcement clicked');
    }
  });

  // Initialize connectivity monitoring
  print('Initializing connectivity service...');
  await ConnectivityService().initialize();

  // Start background sync service
  print('Starting sync service...');
  SyncService().startPeriodicSync();

  SystemChrome.setSystemUIOverlayStyle(AppTheme.statusBarStyle);

  print('App initialization complete');
  runApp(const MyApp());
}

//TODO Text overflow right way
//TODO Confirm delete in product delete
//TODO Font case in searching
