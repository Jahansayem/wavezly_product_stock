import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/services/business_profile_service.dart';

/// Saves "মতামত দিন" feedback to the Supabase `app_feedback` table.
class FeedbackService {
  const FeedbackService();

  static final RegExp _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  /// Inserts one row; returns false when offline or not signed in.
  Future<bool> submit({
    required String rating,
    required String message,
    String? phone,
  }) async {
    try {
      final userId = SupabaseConfig.client.auth.currentUser?.id;
      if (userId == null) return false;
      final shopId = BusinessProfileService.instance.activeBusinessId;
      String? version;
      try {
        version = (await PackageInfo.fromPlatform()).version;
      } catch (_) {}
      final trimmedPhone = phone?.trim();
      await SupabaseConfig.client.from('app_feedback').insert({
        'user_id': userId,
        if (shopId != null && _uuid.hasMatch(shopId)) 'shop_id': shopId,
        'rating': rating,
        'message': message.trim(),
        if (trimmedPhone != null && trimmedPhone.isNotEmpty)
          'phone': trimmedPhone,
        if (version != null) 'app_version': version,
      });
      return true;
    } catch (e) {
      debugPrint('FeedbackService: submit failed: $e');
      return false;
    }
  }
}
