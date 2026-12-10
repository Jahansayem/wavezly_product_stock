import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wavezly/config/database_config.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/features/auth/screens/pin_verification_screen.dart';
import 'package:wavezly/utils/security_helpers.dart';

/// App lock (এ্যাপ লক).
///
/// When enabled, the PIN screen is shown on a cold start and whenever the
/// app comes back from the background after [lockGracePeriod]. The PIN is
/// checked against a locally cached hash of the user's `user_security`
/// PIN, so unlocking works offline.
///
/// The setting is device-wide (SharedPreferences), not per shop, so it
/// survives a shop switch.
class AppLockService {
  AppLockService._();

  static final AppLockService instance = AppLockService._();

  static const String _enabledKey = 'app_lock_enabled';
  static const String _pinHashKeyPrefix = 'app_lock_pin_hash_';

  /// How long the app may sit in the background before it locks again.
  static const Duration lockGracePeriod = Duration(seconds: 30);

  /// Set by [MyApp] so the lock screen can be pushed from anywhere.
  GlobalKey<NavigatorState>? navigatorKey;

  bool _enabled = false;
  bool _lockShowing = false;
  bool _unlockedThisSession = false;
  bool _mainShellActive = false;
  int _suppressDepth = 0;
  DateTime? _pausedAt;

  bool get isEnabled => _enabled;
  bool get isLockShowing => _lockShowing;

  String? get _userId => SupabaseConfig.client.auth.currentUser?.id;

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getBool(_enabledKey);
    if (stored != null) {
      _enabled = stored;
      return;
    }
    // Older builds kept the flag in the local app_settings table.
    try {
      final rows = await DatabaseConfig.database.query(
        'app_settings',
        columns: ['value'],
        where: 'key = ?',
        whereArgs: [_enabledKey],
        limit: 1,
      );
      _enabled = rows.isNotEmpty && rows.first['value'] == '1';
      await prefs.setBool(_enabledKey, _enabled);
    } catch (_) {
      _enabled = false;
    }
  }

  /// Turns the lock on or off. Turning it on needs a cached PIN hash, which
  /// is fetched from the server when missing.
  Future<AppLockToggleResult> setEnabled(bool enabled) async {
    if (enabled) {
      final hash = await cachedPinHash() ?? await refreshPinHashFromServer();
      if (hash == null) return AppLockToggleResult.noPin;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, enabled);
    _enabled = enabled;
    if (enabled) _unlockedThisSession = true;
    return AppLockToggleResult.ok;
  }

  Future<String?> cachedPinHash() async {
    final userId = _userId;
    if (userId == null) return null;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('$_pinHashKeyPrefix$userId');
  }

  Future<void> cachePinHash(String hash) async {
    final userId = _userId;
    if (userId == null || hash.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_pinHashKeyPrefix$userId', hash);
  }

  /// Reads the PIN hash from `user_security` and caches it. Returns null when
  /// offline or when the user has no PIN.
  Future<String?> refreshPinHashFromServer() async {
    final userId = _userId;
    if (userId == null) return null;
    try {
      final row = await SupabaseConfig.client
          .from('user_security')
          .select('pin_hash')
          .eq('user_id', userId)
          .maybeSingle()
          .timeout(const Duration(seconds: 8));
      final hash = row?['pin_hash'] as String?;
      if (hash != null && hash.isNotEmpty) {
        await cachePinHash(hash);
        return hash;
      }
    } catch (e) {
      debugPrint('AppLockService: could not fetch PIN hash: $e');
    }
    return null;
  }

  /// Checks [pin] against the cached hash (fetching it once if missing).
  Future<bool> verifyPin(String pin) async {
    final hash = await cachedPinHash() ?? await refreshPinHashFromServer();
    if (hash == null) return false;
    final ok = SecurityHelpers.verifyPin(pin, hash);
    if (ok) markUnlocked();
    return ok;
  }

  /// Called after any successful PIN entry (login or lock screen).
  void markUnlocked() {
    _unlockedThisSession = true;
    _pausedAt = null;
  }

  /// Called on logout: the next session starts locked again.
  void resetSession() {
    _unlockedThisSession = false;
    _mainShellActive = false;
    _pausedAt = null;
  }

  /// Run [action] (share sheet, camera, file picker…) without the lock
  /// kicking in when the app returns from that system UI.
  Future<T> runWithoutLock<T>(Future<T> Function() action) async {
    _suppressDepth++;
    try {
      return await action();
    } finally {
      // The resumed event can arrive just after the future completes.
      Timer(const Duration(seconds: 2), () {
        if (_suppressDepth > 0) _suppressDepth--;
      });
    }
  }

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  void onPaused() {
    _pausedAt ??= DateTime.now();
  }

  Future<void> onResumed() async {
    final pausedAt = _pausedAt;
    _pausedAt = null;
    if (!shouldLockOnResume(
      enabled: _enabled,
      loggedIn: _userId != null,
      mainShellActive: _mainShellActive,
      suppressed: _suppressDepth > 0,
      pausedAt: pausedAt,
      now: DateTime.now(),
    )) {
      return;
    }
    _unlockedThisSession = false;
    await _showLock();
  }

  /// Called by [MainNavigation] once it is on screen (cold start, or after
  /// login). Locks if enabled and the PIN was not entered this session.
  Future<void> requireUnlockIfEnabled() async {
    _mainShellActive = true;
    if (!_enabled || _unlockedThisSession || _userId == null) return;
    await _showLock();
  }

  /// Pure decision used on resume; kept static so it can be unit tested.
  static bool shouldLockOnResume({
    required bool enabled,
    required bool loggedIn,
    required bool mainShellActive,
    required bool suppressed,
    required DateTime? pausedAt,
    required DateTime now,
    Duration grace = lockGracePeriod,
  }) {
    if (!enabled || !loggedIn || !mainShellActive || suppressed) return false;
    if (pausedAt == null) return false;
    return now.difference(pausedAt) >= grace;
  }

  Future<void> _showLock() async {
    if (_lockShowing) return;
    final navigator = navigatorKey?.currentState;
    if (navigator == null) return;
    _lockShowing = true;
    try {
      await navigator.push<bool>(
        PageRouteBuilder<bool>(
          opaque: true,
          fullscreenDialog: true,
          pageBuilder: (_, __, ___) => const PinVerificationScreen.appLock(),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: const Duration(milliseconds: 150),
        ),
      );
    } finally {
      _lockShowing = false;
    }
  }
}

enum AppLockToggleResult { ok, noPin }
