import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/models/online_store.dart';
import 'package:wavezly/services/image_storage_service.dart';

/// Thrown by [OnlineStoreService.save] when another store took the slug.
class SlugTakenException implements Exception {
  const SlugTakenException();
}

/// Reads and writes the owner's `online_stores` row directly on Supabase
/// (the table is not synced to SQLite).
class OnlineStoreService {
  final SupabaseClient _supabase = SupabaseConfig.client;
  final ImageStorageService _images = ImageStorageService();

  static const String _table = 'online_stores';

  String? get currentUserId => _supabase.auth.currentUser?.id;

  /// The signed-in owner's store, or null when it has not been set up.
  Future<OnlineStore?> fetchMyStore() async {
    final userId = currentUserId;
    if (userId == null) return null;
    final row = await _supabase
        .from(_table)
        .select()
        .eq('user_id', userId)
        .maybeSingle();
    return row == null ? null : OnlineStore.fromMap(row);
  }

  /// Whether [slug] can be used for the caller's store.
  Future<bool> isSlugAvailable(String slug) async {
    final result = await _supabase
        .rpc('is_store_slug_available', params: {'p_slug': slug});
    return result == true;
  }

  /// Creates or updates the caller's store. Throws [SlugTakenException] when
  /// the slug is used by another store.
  Future<OnlineStore> save(OnlineStore store) async {
    try {
      final row = await _supabase
          .from(_table)
          .upsert(store.toMap(), onConflict: 'user_id')
          .select()
          .single();
      return OnlineStore.fromMap(row);
    } on PostgrestException catch (e) {
      if (e.code == '23505' && e.message.contains('slug')) {
        throw const SlugTakenException();
      }
      rethrow;
    }
  }

  Future<String> uploadLogo(File file) => _images.uploadStoreLogo(file);

  Future<String> uploadCover(File file) => _images.uploadStoreCover(file);

  /// Removes an uploaded logo or cover. Never throws.
  Future<void> deleteImage(String url) => _images.deleteStoreAsset(url);
}
