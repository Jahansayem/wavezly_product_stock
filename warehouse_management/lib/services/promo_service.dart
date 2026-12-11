import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:wavezly/config/supabase_config.dart';

/// One row of the Supabase `app_promos` table.
class AppPromo {
  const AppPromo({
    required this.id,
    required this.title,
    this.body = '',
    this.imageUrl,
    this.ctaLabel,
    this.ctaUrl,
    this.minAppVersion,
  });

  final String id;
  final String title;
  final String body;
  final String? imageUrl;
  final String? ctaLabel;
  final String? ctaUrl;
  final String? minAppVersion;

  static String? _str(Object? v) {
    final s = v?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  factory AppPromo.fromJson(Map<String, dynamic> json) => AppPromo(
        id: json['id'].toString(),
        title: _str(json['title']) ?? '',
        body: _str(json['body']) ?? '',
        imageUrl: _str(json['image_url']),
        ctaLabel: _str(json['cta_label']),
        ctaUrl: _str(json['cta_url']),
        minAppVersion: _str(json['min_app_version']),
      );
}

typedef PromoRowsFetcher = Future<List<Map<String, dynamic>>> Function();

/// Fetches the newest active promo for the launch popup.
class PromoService {
  PromoService(
      {PromoRowsFetcher? fetcher, Future<String> Function()? appVersion})
      : _fetcher = fetcher ?? _fetchFromSupabase,
        _appVersion = appVersion ?? _currentAppVersion;

  final PromoRowsFetcher _fetcher;
  final Future<String> Function() _appVersion;

  static Future<List<Map<String, dynamic>>> _fetchFromSupabase() async {
    final now = DateTime.now().toUtc().toIso8601String();
    final rows = await SupabaseConfig.client
        .from('app_promos')
        .select(
          'id, image_url, title, body, cta_label, cta_url, min_app_version',
        )
        .eq('active', true)
        .lte('starts_at', now)
        .or('ends_at.is.null,ends_at.gt.$now')
        .order('starts_at', ascending: false)
        .limit(5);
    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<String> _currentAppVersion() async {
    final info = await PackageInfo.fromPlatform();
    return info.version;
  }

  /// The newest active promo this app version can show, or null (no row,
  /// offline, or the table is missing).
  Future<AppPromo?> fetchNewestActivePromo() async {
    try {
      final rows = await _fetcher();
      if (rows.isEmpty) return null;
      final version = await _appVersion();
      for (final row in rows) {
        final promo = AppPromo.fromJson(row);
        if (promo.title.isEmpty) continue;
        final min = promo.minAppVersion;
        if (min != null && compareVersions(version, min) < 0) continue;
        return promo;
      }
      return null;
    } catch (e) {
      debugPrint('PromoService: fetch failed: $e');
      return null;
    }
  }

  /// Compares dotted versions ('1.10.0' > '1.9.2'); a '+build' suffix and
  /// non-numeric parts count as 0.
  static int compareVersions(String a, String b) {
    List<int> parts(String v) => v
        .split('+')
        .first
        .split('.')
        .map((p) => int.tryParse(p.trim()) ?? 0)
        .toList();
    final pa = parts(a);
    final pb = parts(b);
    final n = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < n; i++) {
      final x = i < pa.length ? pa[i] : 0;
      final y = i < pb.length ? pb[i] : 0;
      if (x != y) return x.compareTo(y);
    }
    return 0;
  }
}
