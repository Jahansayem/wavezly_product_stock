import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wavezly/screens/training/training_videos_tab.dart';
import 'package:wavezly/services/tutorial_video_service.dart';

import '../../widgets/hk/_harness.dart';

void main() {
  hkSetUp();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('empty state links to the call tab', (tester) async {
    var opened = false;
    await pumpHk(
      tester,
      TrainingVideosTab(
        service: TutorialVideoService(fetcher: () async => []),
        onOpenCallTab: () => opened = true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('শীঘ্রই ভিডিও যুক্ত হবে'), findsOneWidget);
    await tester.tap(find.text('প্রশিক্ষণ কল বুক করুন'));
    expect(opened, isTrue);
  });

  testWidgets('offline tap explains that internet is needed', (tester) async {
    await pumpHk(
      tester,
      TrainingVideosTab(
        service: TutorialVideoService(fetcher: () async => [
              {
                'title_bn': 'সহজেই পণ্য বিক্রি করুন',
                'youtube_id': 'abcDEF12345',
                'show_in_training': true,
                'thumbnail_url': '',
              },
            ],),
        isOnline: () async => false,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('সহজেই পণ্য বিক্রি করুন'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('ভিডিও দেখতে ইন্টারনেট সংযোগ প্রয়োজন'), findsOneWidget);
  });
}
