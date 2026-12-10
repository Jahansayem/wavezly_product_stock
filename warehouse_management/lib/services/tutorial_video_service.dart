import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wavezly/config/supabase_config.dart';

/// One row of the Supabase `tutorial_videos` table.
@immutable
class TutorialVideo {
  const TutorialVideo({
    required this.screenKey,
    required this.title,
    required this.youtubeUrl,
    this.thumbnailUrl,
  });

  final String screenKey;
  final String title;
  final String youtubeUrl;
  final String? thumbnailUrl;

  factory TutorialVideo.fromJson(Map<String, dynamic> json) => TutorialVideo(
        screenKey: (json['screen_key'] as String?)?.trim() ?? '',
        title: (json['title'] as String?)?.trim() ?? '',
        youtubeUrl: (json['youtube_url'] as String?)?.trim() ?? '',
        thumbnailUrl: (json['thumbnail_url'] as String?)?.trim(),
      );

  Map<String, dynamic> toJson() => {
        'screen_key': screenKey,
        'title': title,
        'youtube_url': youtubeUrl,
        'thumbnail_url': thumbnailUrl,
      };

  bool get isUsable => screenKey.isNotEmpty && youtubeUrl.isNotEmpty;
}

/// Reads the active rows of the Supabase `tutorial_videos` table.
typedef TutorialVideosFetcher = Future<List<Map<String, dynamic>>> Function();

/// Tutorial video links for [HkEmptyState] cards, keyed by screen.
///
/// Fetches the active rows from Supabase once per app session and keeps the
/// last good list in SharedPreferences, so the cards also show offline. A
/// screen with no active row gets null, and its card stays hidden.
class TutorialVideoService {
  TutorialVideoService({TutorialVideosFetcher? fetcher})
      : _fetcher = fetcher ?? _fetchFromSupabase;

  /// Shared instance used by the app.
  static final TutorialVideoService instance = TutorialVideoService();

  static const String cacheKey = 'tutorial_videos_cache';

  final TutorialVideosFetcher _fetcher;
  Future<List<TutorialVideo>>? _session;

  static Future<List<Map<String, dynamic>>> _fetchFromSupabase() async {
    final rows = await SupabaseConfig.client
        .from('tutorial_videos')
        .select('screen_key, title, youtube_url, thumbnail_url')
        .eq('active', true);
    return List<Map<String, dynamic>>.from(rows);
  }

  /// The video for [screenKey], or null when the screen has no active row.
  Future<TutorialVideo?> forScreen(String screenKey) async {
    final videos = await (_session ??= fetch());
    for (final v in videos) {
      if (v.screenKey == screenKey) return v;
    }
    return null;
  }

  /// The cached list, or null when nothing was cached yet.
  Future<List<TutorialVideo>?> loadCached() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(cacheKey);
      if (raw == null) return null;
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => TutorialVideo.fromJson(Map<String, dynamic>.from(e)))
          .where((v) => v.isUsable)
          .toList();
    } catch (e) {
      debugPrint('TutorialVideoService: cache unreadable: $e');
      return null;
    }
  }

  /// Fresh rows from Supabase, cached. On any failure (offline, RLS, missing
  /// table) returns the cache, or an empty list.
  Future<List<TutorialVideo>> fetch() async {
    try {
      final videos = (await _fetcher())
          .map(TutorialVideo.fromJson)
          .where((v) => v.isUsable)
          .toList();
      await _persist(videos);
      return videos;
    } catch (e) {
      debugPrint('TutorialVideoService: fetch failed: $e');
      return await loadCached() ?? const [];
    }
  }

  Future<void> _persist(List<TutorialVideo> videos) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          cacheKey, jsonEncode(videos.map((v) => v.toJson()).toList()),);
    } catch (e) {
      debugPrint('TutorialVideoService: cache write failed: $e');
    }
  }
}
