import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/models/partner_service.dart';

/// Reads the active rows of the Supabase `partner_services` table.
typedef PartnerServicesFetcher = Future<List<Map<String, dynamic>>> Function();

/// Loads the বাড়তি আয় service list from Supabase, keeping the last good list
/// in SharedPreferences so the tab still works offline.
class PartnerServicesService {
  PartnerServicesService({PartnerServicesFetcher? fetcher})
      : _fetcher = fetcher ?? _fetchFromSupabase;

  static const String cacheKey = 'partner_services_cache';

  final PartnerServicesFetcher _fetcher;

  static Future<List<Map<String, dynamic>>> _fetchFromSupabase() async {
    final rows = await SupabaseConfig.client
        .from('partner_services')
        .select('id, title, description, icon, url, sort_order')
        .eq('active', true)
        .order('sort_order');
    return List<Map<String, dynamic>>.from(rows);
  }

  /// The cached list, or null when nothing was cached yet.
  Future<List<PartnerService>?> loadCached() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(cacheKey);
      if (raw == null) return null;
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => PartnerService.fromJson(Map<String, dynamic>.from(e)))
          .where((s) => s.title.isNotEmpty)
          .toList();
    } catch (e) {
      debugPrint('PartnerServicesService: cache unreadable: $e');
      return null;
    }
  }

  /// Fresh rows from Supabase. On any failure (offline, RLS, missing table)
  /// returns the cache, or [PartnerService.defaults] when there is none.
  Future<List<PartnerService>> fetch() async {
    try {
      final rows = await _fetcher();
      final services = rows
          .map(PartnerService.fromJson)
          .where((s) => s.title.isNotEmpty)
          .toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      await _persist(services);
      return services;
    } catch (e) {
      debugPrint('PartnerServicesService: fetch failed: $e');
      return await loadCached() ?? PartnerService.defaults;
    }
  }

  Future<void> _persist(List<PartnerService> services) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        cacheKey,
        jsonEncode(services.map((s) => s.toJson()).toList()),
      );
    } catch (e) {
      debugPrint('PartnerServicesService: cache write failed: $e');
    }
  }
}
