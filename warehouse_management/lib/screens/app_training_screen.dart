import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/screens/training/training_call_tab.dart';
import 'package:wavezly/screens/training/training_guides_tab.dart';
import 'package:wavezly/screens/training/training_videos_tab.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/hk/hk.dart';

/// অ্যাপ ট্রেইনিং: ট্রেনিং ভিডিও | গাইডলাইন | প্রশিক্ষণ কল.
class AppTrainingScreen extends StatefulWidget {
  const AppTrainingScreen({super.key, this.initialTab = 0});

  /// Index of the tab shown first.
  static const int videosTab = 0;
  static const int guidesTab = 1;
  static const int callTab = 2;

  final int initialTab;

  @override
  State<AppTrainingScreen> createState() => _AppTrainingScreenState();
}

class _AppTrainingScreenState extends State<AppTrainingScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: 3,
    vsync: this,
    initialIndex: widget.initialTab.clamp(0, 2),
  );

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _goTo(int index) => _tabs.animateTo(index);

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.maybeOf(context);
    return Scaffold(
      backgroundColor: ColorPalette.canvas,
      appBar: HkAppBar(title: s.trainingTitle),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(HkSpace.screenMargin),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: ColorPalette.surface,
                borderRadius: BorderRadius.circular(HkRadius.card),
                boxShadow: ColorPalette.cardShadow,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(HkRadius.card),
                child: TabBar(
                  controller: _tabs,
                  labelColor: ColorPalette.primary,
                  unselectedLabelColor: AppTheme.textSecondary,
                  indicatorColor: ColorPalette.primary,
                  indicatorWeight: 2,
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  labelStyle: HkText.body.copyWith(fontSize: 15),
                  unselectedLabelStyle: HkText.body.copyWith(fontSize: 15),
                  tabs: [
                    _tab(s.trainingTabVideos),
                    _tab(s.trainingTabGuides),
                    _tab(s.trainingTabCall),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                TrainingVideosTab(
                    onOpenCallTab: () => _goTo(AppTrainingScreen.callTab),
                ),
                const TrainingGuidesTab(),
                const TrainingCallTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tab(String label) => Tab(
        height: HkSize.minTap,
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
      );
}
