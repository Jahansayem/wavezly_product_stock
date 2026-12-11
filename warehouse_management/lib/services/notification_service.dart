import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wavezly/services/local_notification_cache_service.dart';
import 'package:wavezly/models/local_notification.dart';

class NotificationService {
  static const String appId = '38885689-4f43-4d42-8c17-cbcd852fba07';
  static final LocalNotificationCacheService _cacheService =
      LocalNotificationCacheService();

  /// Initialize OneSignal (call in main.dart)
  /// Sets up listeners to capture and save notifications to local cache.
  ///
  /// Does not ask for POST_NOTIFICATIONS: [PopupCoordinator] shows an
  /// explainer sheet after login and calls [requestPermission] from it.
  static Future<void> initialize() async {
    OneSignal.initialize(appId);

    // Setup notification handlers to save to local cache
    _setupNotificationHandlers();
  }

  /// Setup listeners to capture notifications and save to local cache
  static void _setupNotificationHandlers() {
    // Handle notification received while app is in foreground
    OneSignal.Notifications.addForegroundWillDisplayListener((event) {
      _saveNotificationToCache(event.notification);
      // Allow the notification to display
      event.preventDefault();
    });

    // Handle notification opened/clicked
    OneSignal.Notifications.addClickListener((event) {
      _saveNotificationToCache(event.notification);
    });
  }

  /// Save OneSignal notification to local cache
  static Future<void> _saveNotificationToCache(OSNotification notification) async {
    try {
      final localNotification = LocalNotification(
        notificationId: notification.notificationId,
        title: notification.title ?? 'Notification',
        body: notification.body ?? '',
        additionalData: notification.additionalData,
        receivedAt: DateTime.now(),
        isRead: false,
      );

      await _cacheService.saveNotification(localNotification);
      print('Notification saved to local cache: ${notification.notificationId}');
    } catch (e) {
      print('Error saving notification to cache: $e');
    }
  }

  /// True on Android 13+ (API 33) when POST_NOTIFICATIONS is not granted.
  /// Older Android versions have no runtime notification permission.
  static Future<bool> needsPermission() async {
    try {
      if (!Platform.isAndroid) return false;
      final info = await DeviceInfoPlugin().androidInfo;
      if (info.version.sdkInt < 33) return false;
      return !(await Permission.notification.isGranted);
    } catch (e) {
      debugPrint('NotificationService.needsPermission: $e');
      return false;
    }
  }

  /// Shows the system POST_NOTIFICATIONS dialog through OneSignal.
  /// Returns whether notifications are allowed afterwards.
  static Future<bool> requestPermission() async {
    try {
      return await OneSignal.Notifications.requestPermission(true);
    } catch (e) {
      debugPrint('NotificationService.requestPermission: $e');
      return false;
    }
  }

  /// Set user's external ID for targeting (call after login)
  static Future<void> loginUser(String userId) async {
    await OneSignal.login(userId);
  }

  /// Remove user's external ID (call on logout)
  static Future<void> logoutUser() async {
    await OneSignal.logout();
  }

  /// Get current OneSignal player ID
  static Future<String?> getPlayerId() async {
    return OneSignal.User.pushSubscription.id;
  }
}
