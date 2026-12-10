import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wavezly/services/tutorial_video_service.dart';
import 'package:wavezly/widgets/hk/hk.dart';

import '_harness.dart';

const _row = {
  'screen_key': 'cashbox',
  'title': 'ক্যাশবক্স',
  'youtube_url': 'https://youtu.be/example',
  'thumbnail_url': null,
};

void main() {
  hkSetUp();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('TutorialVideoService', () {
    test('returns the row for a screen and caches it', () async {
      final service = TutorialVideoService(fetcher: () async => [_row]);
      expect((await service.forScreen('cashbox'))?.youtubeUrl,
          'https://youtu.be/example');
      expect(await service.forScreen('stock'), isNull);
      expect((await service.loadCached())?.single.screenKey, 'cashbox');
    });

    test('falls back to the cache when the fetch fails', () async {
      await TutorialVideoService(fetcher: () async => [_row]).fetch();
      final offline =
          TutorialVideoService(fetcher: () async => throw Exception('offline'));
      expect((await offline.forScreen('cashbox'))?.screenKey, 'cashbox');
    });

    test('no cache and failing fetch gives nothing', () async {
      final offline =
          TutorialVideoService(fetcher: () async => throw Exception('offline'));
      expect(await offline.forScreen('cashbox'), isNull);
    });

    test('ignores rows without a url', () async {
      final service = TutorialVideoService(
          fetcher: () async => [
                {..._row, 'youtube_url': ' '},
              ]);
      expect(await service.forScreen('cashbox'), isNull);
    });
  });

  group('HkEmptyState', () {
    testWidgets('hides the tutorial card when the screen has no row',
        (tester) async {
      await pumpHk(
        tester,
        HkEmptyState(
          message: 'আপনার কোন লেনদেন করা নেই',
          screenKey: 'stock',
          tutorialService: TutorialVideoService(fetcher: () async => [_row]),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('আপনার কোন লেনদেন করা নেই'), findsOneWidget);
      expect(find.byType(HkTutorialCard), findsNothing);
    });

    testWidgets('shows the card for an active row and opens it',
        (tester) async {
      TutorialVideo? opened;
      await pumpHk(
        tester,
        HkEmptyState(
          message: 'খালি',
          screenKey: 'cashbox',
          tutorialService: TutorialVideoService(fetcher: () async => [_row]),
          onOpenVideo: (v) => opened = v,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('চলুন শিখে নেই কিভাবে এই ফিচারটি কাজ করে'),
          findsOneWidget);
      await tester.tap(find.byType(HkTutorialCard));
      expect(opened?.youtubeUrl, 'https://youtu.be/example');
    });
  });
}
