import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wavezly/config/supabase_config.dart';

/// One row of the Supabase `tutorial_videos` table: an empty-state card
/// video (with a [screenKey]), a ট্রেনিং ভিডিও row ([showInTraining]), or both.
@immutable
class TutorialVideo {
  const TutorialVideo({
    this.id = '',
    this.screenKey = '',
    String title = '',
    String? titleBn,
    this.titleEn = '',
    this.youtubeId,
    this.youtubeUrl = '',
    this.thumbnailUrl,
    this.sortOrder = 0,
    this.showInTraining = false,
    this.isVertical = false,
  }) : titleBn = titleBn ?? title;

  final String id;
  final String screenKey;
  final String titleBn;
  final String titleEn;

  /// The YouTube video id (preferred over [youtubeUrl]).
  final String? youtubeId;

  /// Legacy full link, from rows added before `youtube_id` existed.
  final String youtubeUrl;
  final String? thumbnailUrl;
  final int sortOrder;
  final bool showInTraining;

  /// Portrait (9:16) video; otherwise 16:9.
  final bool isVertical;

  /// Bangla title (kept for the F3 callers).
  String get title => titleBn;

  /// [titleEn] when [english] and it is set, else [titleBn].
  String titleFor({required bool english}) =>
      english && titleEn.isNotEmpty ? titleEn : titleBn;

  /// The YouTube id from [youtubeId], or parsed from [youtubeUrl].
  String? get videoId {
    final id = youtubeId?.trim();
    if (id != null && id.isNotEmpty) return id;
    return parseYoutubeId(youtubeUrl);
  }

  /// True when there is something to play.
  bool get hasVideo => videoId != null;

  /// Link that opens the video in the YouTube app or the browser.
  Uri? get watchUri {
    final id = videoId;
    if (id != null) return Uri.parse('https://youtu.be/$id');
    return youtubeUrl.isEmpty ? null : Uri.tryParse(youtubeUrl);
  }

  /// [thumbnailUrl], or YouTube's own thumbnail for [videoId].
  String? get thumbnail {
    final t = thumbnailUrl?.trim();
    if (t != null && t.isNotEmpty) return t;
    final id = videoId;
    return id == null ? null : 'https://img.youtube.com/vi/$id/hqdefault.jpg';
  }

  /// Usable on an empty-state card.
  bool get isUsable => screenKey.isNotEmpty && hasVideo;

  static final RegExp _idPattern = RegExp(r'^[A-Za-z0-9_-]{6,20}$');

  /// The video id in a youtu.be / youtube.com watch, shorts or embed link.
  static String? parseYoutubeId(String? url) {
    final uri = Uri.tryParse(url?.trim() ?? '');
    if (uri == null || uri.host.isEmpty) return null;
    final host = uri.host.replaceFirst('www.', '').replaceFirst('m.', '');
    String? id;
    if (host == 'youtu.be') {
      id = uri.pathSegments.isEmpty ? null : uri.pathSegments.first;
    } else if (host.endsWith('youtube.com')) {
      final segs = uri.pathSegments;
      if (uri.queryParameters['v'] != null) {
        id = uri.queryParameters['v'];
      } else if (segs.length >= 2 &&
          const {'shorts', 'embed', 'live', 'v'}.contains(segs.first)) {
        id = segs[1];
      }
    }
    return id != null && _idPattern.hasMatch(id) ? id : null;
  }

  factory TutorialVideo.fromJson(Map<String, dynamic> json) {
    String str(String k) => (json[k] as String?)?.trim() ?? '';
    final legacyTitle = str('title');
    final bn = str('title_bn');
    final yt = str('youtube_id');
    return TutorialVideo(
      id: str('id'),
      screenKey: str('screen_key'),
      titleBn: bn.isNotEmpty ? bn : legacyTitle,
      titleEn: str('title_en'),
      youtubeId: yt.isEmpty ? null : yt,
      youtubeUrl: str('youtube_url'),
      thumbnailUrl: (json['thumbnail_url'] as String?)?.trim(),
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      showInTraining: json['show_in_training'] == true,
      isVertical: json['is_vertical'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'screen_key': screenKey,
        'title': titleBn,
        'title_bn': titleBn,
        'title_en': titleEn,
        'youtube_id': youtubeId,
        'youtube_url': youtubeUrl,
        'thumbnail_url': thumbnailUrl,
        'sort_order': sortOrder,
        'show_in_training': showInTraining,
        'is_vertical': isVertical,
      };
}

/// Reads the active rows of the Supabase `tutorial_videos` table.
typedef TutorialVideosFetcher = Future<List<Map<String, dynamic>>> Function();

/// Tutorial videos for [HkEmptyState] cards (by screen) and the ট্রেনিং
/// ভিডিও tab.
///
/// Fetches the active rows from Supabase once per app session and keeps the
/// last good list in SharedPreferences, so both also work offline. Rows with
/// no video are dropped.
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
        .select('id, screen_key, title, title_bn, title_en, youtube_id, '
            'youtube_url, thumbnail_url, sort_order, show_in_training, '
            'is_vertical')
        .eq('active', true);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<TutorialVideo>> _all() => _session ??= fetch();

  /// The video for [screenKey], or null when the screen has no active row.
  Future<TutorialVideo?> forScreen(String screenKey) async {
    for (final v in await _all()) {
      if (v.screenKey == screenKey) return v;
    }
    return null;
  }

  /// The ট্রেনিং ভিডিও list, by sort order. [refresh] fetches again.
  Future<List<TutorialVideo>> trainingVideos({bool refresh = false}) async {
    if (refresh) _session = fetch();
    final list = (await _all()).where((v) => v.showInTraining).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return list;
  }

  /// The cached list, or null when nothing was cached yet.
  Future<List<TutorialVideo>?> loadCached() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(cacheKey);
      if (raw == null) return null;
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => TutorialVideo.fromJson(Map<String, dynamic>.from(e)))
          .where((v) => v.hasVideo)
          .toList();
    } catch (e) {
      debugPrint('TutorialVideoService: cache unreadable: $e');
      return null;
    }
  }

  /// Fresh rows from Supabase, cached. On any failure (offline, RLS, missing
  /// table or column) returns the cache, or an empty list.
  Future<List<TutorialVideo>> fetch() async {
    try {
      final videos = (await _fetcher())
          .map(TutorialVideo.fromJson)
          .where((v) => v.hasVideo)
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
        cacheKey,
        jsonEncode(videos.map((v) => v.toJson()).toList()),
      );
    } catch (e) {
      debugPrint('TutorialVideoService: cache write failed: $e');
    }
  }
}
