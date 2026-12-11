import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wavezly/services/tutorial_video_service.dart';

Map<String, dynamic> _row(int order, {String? id, bool training = true}) => {
      'id': 'row-$order',
      'screen_key': null,
      'title': 'টপিক $order',
      'title_bn': 'টপিক $order',
      'title_en': 'Topic $order',
      'youtube_id': id,
      'youtube_url': null,
      'thumbnail_url': null,
      'sort_order': order,
      'show_in_training': training,
      'is_vertical': order.isEven,
    };

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('training list: sorted, training rows only, rows without video hidden',
      () async {
    final service = TutorialVideoService(fetcher: () async => [
          _row(3, id: 'ccccccccccc'),
          _row(1, id: 'aaaaaaaaaaa'),
          _row(2), // no video yet
          _row(4, id: 'ddddddddddd', training: false),
        ],);
    final list = await service.trainingVideos();
    expect(list.map((v) => v.sortOrder), [1, 3]);
    expect(list.first.titleFor(english: true), 'Topic 1');
    expect(list.first.titleFor(english: false), 'টপিক 1');
    expect(list[1].isVertical, isFalse);
  });

  test('thumbnail falls back to the YouTube image', () {
    final v = TutorialVideo.fromJson(_row(1, id: 'aaaaaaaaaaa'));
    expect(v.thumbnail, 'https://img.youtube.com/vi/aaaaaaaaaaa/hqdefault.jpg');
    expect(v.watchUri.toString(), 'https://youtu.be/aaaaaaaaaaa');
  });

  test('parses legacy youtube_url links', () {
    for (final url in [
      'https://youtu.be/abcDEF12345',
      'https://www.youtube.com/watch?v=abcDEF12345&t=3',
      'https://youtube.com/shorts/abcDEF12345',
      'https://m.youtube.com/embed/abcDEF12345',
    ]) {
      expect(TutorialVideo.parseYoutubeId(url), 'abcDEF12345', reason: url);
    }
    expect(TutorialVideo.parseYoutubeId('https://example.com/x'), isNull);
    expect(TutorialVideo.parseYoutubeId(''), isNull);
  });

  test('old cache format (F3 rows) still parses', () async {
    SharedPreferences.setMockInitialValues({
      TutorialVideoService.cacheKey:
          '[{"screen_key":"cashbox","title":"ক্যাশবক্স","youtube_url":"https://youtu.be/abcDEF12345","thumbnail_url":null}]',
    });
    final cached = await TutorialVideoService().loadCached();
    expect(cached!.single.screenKey, 'cashbox');
    expect(cached.single.videoId, 'abcDEF12345');
    expect(cached.single.title, 'ক্যাশবক্স');
  });

  test('fetch failure falls back to the cached training list', () async {
    await TutorialVideoService(
      fetcher: () async => [_row(1, id: 'aaaaaaaaaaa')],
    ).fetch();
    final offline =
        TutorialVideoService(fetcher: () async => throw Exception('offline'));
    expect((await offline.trainingVideos()).single.id, 'row-1');
  });
}
