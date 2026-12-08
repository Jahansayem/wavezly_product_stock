import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../models/billing_entitlement.dart';

class BillingAccessException implements Exception {
  final String message;

  BillingAccessException(this.message);

  @override
  String toString() => message;
}

class BillingAccessService {
  BillingAccessService._();

  static final BillingAccessService instance = BillingAccessService._();
  static const _cacheKey = 'billing_entitlement_cache';

  final ValueNotifier<BillingEntitlement?> entitlementNotifier =
      ValueNotifier<BillingEntitlement?>(null);

  BillingEntitlement? get entitlement => entitlementNotifier.value;
  bool get isReadOnly => entitlement?.readOnly ?? false;

  Future<void> initialize() async {
    await _loadCachedEntitlement();
  }

  Future<void> refresh() async {
    final user = SupabaseConfig.client.auth.currentUser;
    if (user == null) {
      await clear();
      return;
    }

    try {
      final profile = await SupabaseConfig.client
          .from('profiles')
          .select('owner_id, role')
          .eq('id', user.id)
          .maybeSingle();

      final ownerIdValue = profile?['owner_id'] as String?;
      final ownerId = (ownerIdValue?.trim().isNotEmpty ?? false)
          ? ownerIdValue!
          : user.id;

      final response = await SupabaseConfig.client
          .from('subscription_entitlements')
          .select()
          .eq('effective_owner_id', ownerId)
          .maybeSingle();

      final nextEntitlement = response != null
          ? BillingEntitlement.fromJson(response)
          : const BillingEntitlement(
              status: 'pending_assignment',
              readOnly: false,
              supportChannel: 'Manual approval',
            );

      await _persistEntitlement(nextEntitlement);
      entitlementNotifier.value = nextEntitlement;
    } on PostgrestException catch (error) {
      debugPrint('Failed to refresh billing entitlement: ${error.message}');
    } catch (error) {
      debugPrint('Failed to refresh billing entitlement: $error');
    }
  }

  Future<void> clear() async {
    entitlementNotifier.value = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cacheKey);
  }

  Future<void> ensureCanWrite({
    String fallbackMessage =
        'Your account is in read-only mode. Contact support to restore write access.',
  }) async {
    if (isReadOnly) {
      throw BillingAccessException(buildWriteBlockedMessage() ?? fallbackMessage);
    }
  }

  String? buildSubscriptionSummary() {
    final value = entitlement;
    if (value == null) return null;
    if (value.planName != null && value.planName!.trim().isNotEmpty) {
      return value.planName!.trim();
    }

    switch (value.status) {
      case 'trialing':
        return 'Trial active';
      case 'grace':
        return 'Grace period';
      case 'active':
        return 'Subscription active';
      case 'expired':
        return 'Expired';
      case 'cancelled':
        return 'Cancelled';
      default:
        return 'Pending assignment';
    }
  }

  String? buildStatusDetail() {
    final value = entitlement;
    if (value == null) return null;

    if (value.isTrialing && value.trialEndsAt != null) {
      return 'Trial ends ${_formatDate(value.trialEndsAt!)}';
    }
    if (value.isGrace && value.graceEndsAt != null) {
      return 'Grace ends ${_formatDate(value.graceEndsAt!)}';
    }
    if (value.subscriptionEndsAt != null) {
      return 'Access until ${_formatDate(value.subscriptionEndsAt!)}';
    }

    return value.readOnly
        ? 'Read-only mode is enabled.'
        : 'Manual billing assignment is pending.';
  }

  String? buildWriteBlockedMessage() {
    final detail = buildStatusDetail();
    return detail == null ? null : 'Write access is blocked. $detail';
  }

  Future<void> _loadCachedEntitlement() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cacheKey);
    if (raw == null || raw.isEmpty) return;

    try {
      entitlementNotifier.value =
          BillingEntitlement.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (error) {
      debugPrint('Failed to parse billing entitlement cache: $error');
    }
  }

  Future<void> _persistEntitlement(BillingEntitlement entitlement) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey, jsonEncode(entitlement.toJson()));
  }

  static String _formatDate(DateTime dateTime) {
    final local = dateTime.toLocal();
    final year = local.year.toString().padLeft(4, '0');
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}
