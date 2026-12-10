import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wavezly/config/supabase_config.dart';

/// One shop (দোকান) owned by the user: a `user_business_profiles` row.
class BusinessProfile {
  final String id;
  final String userId;
  final String shopName;
  final DateTime? createdAt;

  const BusinessProfile({
    required this.id,
    required this.userId,
    required this.shopName,
    this.createdAt,
  });

  factory BusinessProfile.fromMap(Map<String, dynamic> map) {
    return BusinessProfile(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      shopName: (map['shop_name'] as String?)?.trim().isNotEmpty == true
          ? (map['shop_name'] as String).trim()
          : 'Halkhata',
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? ''),
    );
  }
}

/// Multi-shop support (দোকান পরিবর্তন করুন).
///
/// Every synced row on the server carries the `business_id` of the shop it
/// belongs to. On the device each shop has its own SQLite file, so local
/// queries need no change: [DatabaseConfig] opens the file for
/// [activeBusinessId].
///
/// The user's first shop (the [primaryBusinessId]) keeps the original
/// `wavezly.db`, so data created before multi-shop support stays in place.
class BusinessProfileService {
  BusinessProfileService._();

  static final BusinessProfileService instance = BusinessProfileService._();

  static const String activeKey = 'active_business_id';
  static const String primaryKey = 'primary_business_id';
  static const String _activeNameKey = 'active_business_name';

  String? _activeBusinessId;
  String? _primaryBusinessId;
  String? _activeShopName;

  /// Notifies when the active shop changes (id).
  final ValueNotifier<String?> activeNotifier = ValueNotifier<String?>(null);

  String? get activeBusinessId => _activeBusinessId;
  String? get primaryBusinessId => _primaryBusinessId;
  String? get activeShopName => _activeShopName;

  /// Loads the cached ids. Runs before the database opens, offline.
  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _activeBusinessId = prefs.getString(activeKey);
    _primaryBusinessId = prefs.getString(primaryKey);
    _activeShopName = prefs.getString(_activeNameKey);
    activeNotifier.value = _activeBusinessId;
  }

  /// SQLite file for [businessId]: the primary shop (or an unknown one)
  /// uses the legacy file name.
  static String databaseFileFor({
    required String? businessId,
    required String? primaryBusinessId,
    String legacyName = 'wavezly.db',
  }) {
    if (businessId == null ||
        businessId.isEmpty ||
        businessId == primaryBusinessId) {
      return legacyName;
    }
    final safe = businessId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
    return 'wavezly_$safe.db';
  }

  String get currentDatabaseFile => databaseFileFor(
        businessId: _activeBusinessId,
        primaryBusinessId: _primaryBusinessId,
      );

  /// Shops visible to the signed-in user (own, and the owner's for staff),
  /// oldest first.
  Future<List<BusinessProfile>> listProfiles() async {
    final rows = await SupabaseConfig.client
        .from('user_business_profiles')
        .select('id, user_id, shop_name, created_at')
        .order('created_at', ascending: true);
    return (rows as List)
        .map((row) => BusinessProfile.fromMap(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  /// Makes sure an active and primary shop are known. Safe to call often;
  /// it only hits the network when something is missing. Returns the
  /// active id (null when offline on a fresh install, or for staff without
  /// a shop).
  Future<String?> ensureResolved() async {
    if (_activeBusinessId != null && _primaryBusinessId != null) {
      return _activeBusinessId;
    }
    if (SupabaseConfig.client.auth.currentUser == null) return null;
    try {
      final profiles = await listProfiles();
      if (profiles.isEmpty) return null;
      final prefs = await SharedPreferences.getInstance();
      if (_primaryBusinessId == null) {
        _primaryBusinessId = profiles.first.id;
        await prefs.setString(primaryKey, _primaryBusinessId!);
      }
      if (_activeBusinessId == null) {
        final primary = profiles.first;
        await _setActive(primary.id, primary.shopName);
      }
    } catch (e) {
      debugPrint('BusinessProfileService: resolve failed: $e');
    }
    return _activeBusinessId;
  }

  /// Name of the active shop, fresh from the server (cached for offline).
  Future<String?> fetchActiveShopName() async {
    final id = await ensureResolved();
    if (id == null) return _activeShopName;
    final row = await SupabaseConfig.client
        .from('user_business_profiles')
        .select('shop_name')
        .eq('id', id)
        .maybeSingle();
    final name = (row?['shop_name'] as String?)?.trim();
    if (name != null && name.isNotEmpty && name != _activeShopName) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_activeNameKey, name);
      _activeShopName = name;
    }
    return name ?? _activeShopName;
  }

  /// Creates a new shop for the current user and returns it.
  Future<BusinessProfile> createProfile(String shopName) async {
    final user = SupabaseConfig.client.auth.currentUser;
    if (user == null) {
      throw Exception('No authenticated user. Please login first.');
    }
    final row = await SupabaseConfig.client
        .from('user_business_profiles')
        .insert({
          'user_id': user.id,
          'shop_name': shopName.trim(),
          'terms_accepted': true,
          'onboarding_completed_at': DateTime.now().toIso8601String(),
        })
        .select('id, user_id, shop_name, created_at')
        .single();
    return BusinessProfile.fromMap(Map<String, dynamic>.from(row));
  }

  /// Records [profile] as the active shop. The caller is responsible for
  /// reopening the database (see [DatabaseConfig.switchBusiness]).
  Future<void> setActive(BusinessProfile profile) =>
      _setActive(profile.id, profile.shopName);

  Future<void> _setActive(String id, String shopName) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(activeKey, id);
    await prefs.setString(_activeNameKey, shopName);
    _activeBusinessId = id;
    _activeShopName = shopName;
    activeNotifier.value = id;
  }

  /// Forget the shops on logout so the next user starts clean.
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(activeKey);
    await prefs.remove(primaryKey);
    await prefs.remove(_activeNameKey);
    _activeBusinessId = null;
    _primaryBusinessId = null;
    _activeShopName = null;
    activeNotifier.value = null;
  }
}
