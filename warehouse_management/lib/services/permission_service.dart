import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_permission.dart';
import '../models/user_profile.dart';
import 'user_service.dart';

/// What the signed-in account may open.
class AccessState {
  const AccessState({
    required this.isOwner,
    required this.isActive,
    required this.granted,
  });

  /// Before the profile is known: behave as before this feature (owner).
  static const unknown =
      AccessState(isOwner: true, isActive: true, granted: {});

  final bool isOwner;
  final bool isActive;
  final Set<AppPermission> granted;

  bool can(AppPermission permission) =>
      isOwner || (isActive && granted.contains(permission));

  factory AccessState.fromProfile(UserProfile profile) => AccessState(
        isOwner: !profile.isStaff,
        isActive: profile.isActive,
        granted: profile.grantedPermissions,
      );

  Map<String, dynamic> toJson() => {
        'is_owner': isOwner,
        'is_active': isActive,
        'permissions': permissionsToMap(granted),
      };

  factory AccessState.fromJson(Map<String, dynamic> json) => AccessState(
        isOwner: json['is_owner'] as bool? ?? true,
        isActive: json['is_active'] as bool? ?? true,
        granted: permissionsFromMap({
          for (final e in (json['permissions'] as Map? ?? {}).entries)
            e.key.toString(): e.value == true,
        }),
      );
}

/// Per-feature access for STAFF accounts. Owners can do everything.
/// Listen to [accessNotifier] to rebuild when the profile loads.
class PermissionService {
  PermissionService._();

  static final PermissionService instance = PermissionService._();
  static const _cacheKey = 'staff_access_cache';

  final ValueNotifier<AccessState> accessNotifier =
      ValueNotifier<AccessState>(AccessState.unknown);

  AccessState get access => accessNotifier.value;
  bool get isOwner => access.isOwner;
  bool get isDeactivatedStaff => !access.isOwner && !access.isActive;

  bool can(AppPermission permission) => access.can(permission);

  /// Loads the last known access so the first frame is already filtered.
  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null) return;
      accessNotifier.value =
          AccessState.fromJson(json.decode(raw) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('Failed to read cached access: $e');
    }
  }

  /// Reloads the signed-in profile (falls back to its offline cache).
  Future<AccessState> refresh() async {
    try {
      final profile = await UserService().getCurrentUserProfile();
      if (profile == null) return access;
      final next = AccessState.fromProfile(profile);
      accessNotifier.value = next;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, json.encode(next.toJson()));
    } catch (e) {
      debugPrint('Failed to refresh access: $e');
    }
    return access;
  }

  Future<void> clear() async {
    accessNotifier.value = AccessState.unknown;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cacheKey);
  }
}
