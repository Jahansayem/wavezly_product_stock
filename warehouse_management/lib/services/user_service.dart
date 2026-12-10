import 'package:wavezly/services/business_profile_service.dart';
import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/database_config.dart';
import '../config/supabase_config.dart';
import '../models/user_profile.dart';
import 'billing_access_service.dart';

/// UserService
/// Handles all user management operations including CRUD for profiles
/// Supports multi-tenant staff management (OWNER + STAFF roles)

class UserService {
  final _supabase = SupabaseConfig.client;

  /// Get all users (owner + their staff)
  /// RLS automatically filters to show only business-related users
  Future<List<UserProfile>> getUsers() async {
    try {
      final response = await _supabase
          .from('profiles')
          .select()
          .order('created_at', ascending: false);

      return (response as List)
          .map((json) => UserProfile.fromJson(json))
          .toList();
    } catch (e) {
      print('Error fetching users: $e');
      rethrow;
    }
  }

  /// Get user by ID
  Future<UserProfile?> getUserById(String id) async {
    try {
      final response =
          await _supabase.from('profiles').select().eq('id', id).maybeSingle();

      return response != null ? UserProfile.fromJson(response) : null;
    } catch (e) {
      print('Error fetching user by ID: $e');
      rethrow;
    }
  }

  /// Get current user's profile
  Future<UserProfile?> getCurrentUserProfile() async {
    try {
      final authUser = _supabase.auth.currentUser;
      if (authUser == null) return null;
      final userId = authUser.id;

      UserProfile? profile;
      try {
        profile = await getUserById(userId);
        // Same source as the User List: use its row for this account when the
        // direct lookup returns nothing.
        if (profile == null) {
          final users = await getUsers();
          for (final user in users) {
            if (user.id == userId) {
              profile = user;
              break;
            }
          }
        }
      } catch (e) {
        // Offline or server error: fall back to the last profile seen.
        print('Profile fetch failed, using cached profile: $e');
        profile = await _readCachedProfile(userId);
      }

      // The account's own phone (it signs in with it) fills a missing phone
      // and stands in when there is no profile row at all.
      final authPhone = _authPhone(authUser);
      if (profile == null) {
        if (authPhone == null) return null;
        final createdAt =
            DateTime.tryParse(authUser.createdAt) ?? DateTime.now();
        return UserProfile(
          id: userId,
          name: (authUser.userMetadata?['name'] as String?)?.trim() ?? '',
          phone: authPhone,
          email: authUser.email,
          role: 'OWNER',
          isActive: true,
          createdAt: createdAt,
          updatedAt: createdAt,
        );
      }

      if ((profile.phone ?? '').trim().isEmpty && authPhone != null) {
        profile = profile.copyWith(phone: authPhone);
      }
      await _cacheProfile(profile);
      return profile;
    } catch (e) {
      print('Error fetching current user profile: $e');
      rethrow;
    }
  }

  static const String _profileCacheKey = 'current_user_profile_cache';

  String? _authPhone(User authUser) {
    final candidates = [
      authUser.phone,
      authUser.userMetadata?['phone']?.toString(),
    ];
    for (final candidate in candidates) {
      final value = candidate?.trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return null;
  }

  Future<void> _cacheProfile(UserProfile profile) async {
    try {
      await DatabaseConfig.database.insert(
        'app_settings',
        {'key': _profileCacheKey, 'value': json.encode(profile.toJson())},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      print('Failed to cache profile: $e');
    }
  }

  Future<UserProfile?> _readCachedProfile(String userId) async {
    try {
      final rows = await DatabaseConfig.database.query(
        'app_settings',
        columns: ['value'],
        where: 'key = ?',
        whereArgs: [_profileCacheKey],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      final raw = rows.first['value'] as String?;
      if (raw == null) return null;
      final profile =
          UserProfile.fromJson(json.decode(raw) as Map<String, dynamic>);
      return profile.id == userId ? profile : null;
    } catch (e) {
      print('Failed to read cached profile: $e');
      return null;
    }
  }

  /// Create the staff member's login (owner only) through the create_staff
  /// edge function. It makes the auth user `phone-88<number>@halkhata.app`
  /// and a 5-digit PIN; the owner hands the PIN to the staff member.
  /// [phone] is the local 11-digit number (01XXXXXXXXX).
  Future<({String userId, String pin})> provisionStaffLogin({
    required String name,
    required String phone,
    required String staffRole,
    required Map<String, bool> permissions,
  }) async {
    await BillingAccessService.instance.ensureCanWrite();
    final data = await _invokeStaffFunction({
      'action': 'create',
      'name': name,
      'phone': phone,
      'staff_role': staffRole,
      'permissions': permissions,
    });
    return (
      userId: data['user_id'] as String,
      pin: data['pin'] as String,
    );
  }

  Future<Map<String, dynamic>> _invokeStaffFunction(
      Map<String, dynamic> body) async {
    try {
      final response =
          await _supabase.functions.invoke('create_staff', body: body);
      final data = response.data;
      if (data is Map && data['success'] == true) {
        return Map<String, dynamic>.from(data);
      }
      throw StaffAccountException(
          data is Map ? data['error']?.toString() : null);
    } on FunctionException catch (e) {
      final details = e.details;
      throw StaffAccountException(
          details is Map ? details['error']?.toString() : e.reasonPhrase);
    }
  }

  /// Create staff user (owner only)
  /// The auth user must exist first (see [provisionStaffLogin]). The signup
  /// trigger has usually made the STAFF row already, so this upserts it.
  Future<void> createStaff({
    required String authUserId,
    required String name,
    String? phone,
    String? staffRole,
    Map<String, bool> permissions = const {},
  }) async {
    try {
      await BillingAccessService.instance.ensureCanWrite();
      final currentUserId = _supabase.auth.currentUser?.id;
      if (currentUserId == null) {
        throw Exception('Not authenticated');
      }

      await _supabase.from('profiles').upsert({
        'id': authUserId,
        'name': name,
        'phone': phone,
        'role': 'STAFF',
        'owner_id': currentUserId,
        'is_active': true,
        'staff_role': staffRole,
        'permissions': permissions,
      }, onConflict: 'id');
    } catch (e) {
      print('Error creating staff: $e');
      rethrow;
    }
  }

  /// Change a staff member's job title, permissions or active flag (owner only).
  Future<void> updateStaffAccess(
    String userId, {
    String? staffRole,
    Map<String, bool>? permissions,
    bool? isActive,
  }) async {
    await BillingAccessService.instance.ensureCanWrite();
    await _supabase.from('profiles').update({
      if (staffRole != null) 'staff_role': staffRole,
      if (permissions != null) 'permissions': permissions,
      if (isActive != null) 'is_active': isActive,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', userId);
  }

  /// Update user profile
  Future<void> updateUser(UserProfile user) async {
    try {
      await _supabase
          .from('profiles')
          .update(user.toUpdateJson())
          .eq('id', user.id);
    } catch (e) {
      print('Error updating user: $e');
      rethrow;
    }
  }

  /// Update user name
  Future<void> updateUserName(String userId, String newName) async {
    try {
      await _supabase.from('profiles').update({
        'name': newName,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', userId);
    } catch (e) {
      print('Error updating user name: $e');
      rethrow;
    }
  }

  /// Update user phone
  Future<void> updateUserPhone(String userId, String? newPhone) async {
    try {
      await _supabase.from('profiles').update({
        'phone': newPhone,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', userId);
    } catch (e) {
      print('Error updating user phone: $e');
      rethrow;
    }
  }

  /// Toggle user active status
  Future<void> toggleUserStatus(String userId, bool isActive) async {
    try {
      await BillingAccessService.instance.ensureCanWrite();
      await _supabase.from('profiles').update({
        'is_active': isActive,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', userId);
    } catch (e) {
      print('Error toggling user status: $e');
      rethrow;
    }
  }

  /// Delete user (owner can delete staff)
  /// Deletes the auth user through the create_staff function, then the profile.
  Future<void> deleteUser(String userId) async {
    try {
      await BillingAccessService.instance.ensureCanWrite();
      // Remove the login too, so the number can no longer sign in.
      try {
        await _invokeStaffFunction({'action': 'delete', 'user_id': userId});
      } catch (e) {
        print('Staff login delete failed, removing profile only: $e');
      }
      await _supabase.from('profiles').delete().eq('id', userId);
    } catch (e) {
      print('Error deleting user: $e');
      rethrow;
    }
  }

  /// Search users by name, phone, or role
  /// Returns all users if query is empty
  Future<List<UserProfile>> searchUsers(String query) async {
    try {
      if (query.isEmpty) return getUsers();

      final response = await _supabase
          .from('profiles')
          .select()
          .or('name.ilike.%$query%,phone.ilike.%$query%,role.ilike.%$query%')
          .order('created_at', ascending: false);

      return (response as List)
          .map((json) => UserProfile.fromJson(json))
          .toList();
    } catch (e) {
      print('Error searching users: $e');
      rethrow;
    }
  }

  /// Get active users count
  Future<int> getActiveUsersCount() async {
    try {
      final users = await getUsers();
      return users.where((u) => u.isActive).length;
    } catch (e) {
      print('Error getting active users count: $e');
      return 0;
    }
  }

  /// Get shop name with fallback logic
  /// Priority: user_business_profiles.shop_name → profiles.name → 'Halkhata'
  Future<String> getShopNameWithFallback() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return 'Halkhata';

      // Try shop_name from user_business_profiles first
      try {
        final shopName =
            await BusinessProfileService.instance.fetchActiveShopName();
        if (shopName != null && shopName.toString().trim().isNotEmpty) {
          return shopName.toString().trim();
        }
      } catch (e) {
        print('Could not fetch shop_name from user_business_profiles: $e');
      }

      // Fallback to profiles.name
      try {
        final userProfile = await getCurrentUserProfile();
        if (userProfile?.name != null && userProfile!.name!.trim().isNotEmpty) {
          return userProfile.name!.trim();
        }
      } catch (e) {
        print('Could not fetch name from profiles: $e');
      }

      // Final fallback
      return 'Halkhata';
    } catch (e) {
      print('Error in getShopNameWithFallback: $e');
      return 'Halkhata';
    }
  }

  /// Get staff count (excluding owners)
  Future<int> getStaffCount() async {
    try {
      final users = await getUsers();
      return users.where((u) => u.isStaff).length;
    } catch (e) {
      print('Error getting staff count: $e');
      return 0;
    }
  }

  /// Get only active users
  Future<List<UserProfile>> getActiveUsers() async {
    try {
      final users = await getUsers();
      return users.where((u) => u.isActive).toList();
    } catch (e) {
      print('Error getting active users: $e');
      rethrow;
    }
  }

  /// Get only staff users
  Future<List<UserProfile>> getStaffUsers() async {
    try {
      final users = await getUsers();
      return users.where((u) => u.isStaff).toList();
    } catch (e) {
      print('Error getting staff users: $e');
      rethrow;
    }
  }

  /// Check if current user is owner
  Future<bool> isCurrentUserOwner() async {
    try {
      final profile = await getCurrentUserProfile();
      return profile?.isOwner ?? false;
    } catch (e) {
      print('Error checking if current user is owner: $e');
      return false;
    }
  }

  /// Check if current user is staff
  Future<bool> isCurrentUserStaff() async {
    try {
      final profile = await getCurrentUserProfile();
      return profile?.isStaff ?? false;
    } catch (e) {
      print('Error checking if current user is staff: $e');
      return false;
    }
  }
}

/// A create_staff edge function failure. [code] is its error text, e.g.
/// PHONE_EXISTS.
class StaffAccountException implements Exception {
  StaffAccountException(this.code);

  final String? code;

  bool get phoneExists => code == 'PHONE_EXISTS';

  /// Bengali message for the UI.
  String get message {
    if (phoneExists) return 'এই নম্বরে আগেই একটি অ্যাকাউন্ট আছে';
    if (code == 'Only the owner can manage staff') {
      return 'শুধু মালিক ইউজার যুক্ত করতে পারেন';
    }
    return 'ইউজার তৈরি করা যায়নি, আবার চেষ্টা করুন';
  }

  @override
  String toString() => 'StaffAccountException($code)';
}
