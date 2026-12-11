import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/services/tutorial_video_service.dart';
import 'package:wavezly/sync/connectivity_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/widgets/hk/hk_icon.dart';
import 'package:wavezly/widgets/training/training_video_player.dart';

/// ট্রেনিং ভিডিও: the active training videos from `tutorial_videos`, by sort
/// order. Works offline from the cache; playing needs the internet.
class TrainingVideosTab extends StatefulWidget {
  const TrainingVideosTab({
    super.key,
    this.onOpenCallTab,
    this.service,
    this.isOnline,
  });

  /// Switches the training screen to the প্রশিক্ষণ কল tab.
  final VoidCallback? onOpenCallTab;

  /// Defaults to [TutorialVideoService.instance].
  final TutorialVideoService? service;

  /// Defaults to [ConnectivityService.checkOnline].
  final Future<bool> Function()? isOnline;

  @override
  State<TrainingVideosTab> createState() => _TrainingVideosTabState();
}

class _TrainingVideosTabState extends State<TrainingVideosTab>
    with AutomaticKeepAliveClientMixin {
  late Future<List<TutorialVideo>> _videos = _service.trainingVideos();

  TutorialVideoService get _service =>
      widget.service ?? TutorialVideoService.instance;

  @override
  bool get wantKeepAlive => true;

  Future<void> _refresh() async {
    final next = _service.trainingVideos(refresh: true);
    setState(() => _videos = next);
    await next;
  }

  Future<void> _play(TutorialVideo video) async {
    final strings = AppStrings.maybeOf(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final online =
        await (widget.isOnline ?? ConnectivityService().checkOnline)();
    if (!mounted) return;
    if (!online) {
      messenger?.showSnackBar(
        SnackBar(content: Text(strings.trainingVideoNeedsInternet)),
      );
      return;
    }
    await showTrainingVideo(context, video);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = AppStrings.maybeOf(context);
    return FutureBuilder<List<TutorialVideo>>(
      future: _videos,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final videos = snap.data ?? const <TutorialVideo>[];
        return RefreshIndicator(
          onRefresh: _refresh,
          child: videos.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    const SizedBox(height: 48),
                    const Center(
                      child: HkIcon(HkIcons.appTraining, size: 96),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      s.trainingVideosEmpty,
                      textAlign: TextAlign.center,
                      style: HkText.body.copyWith(
                        fontSize: 16,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    if (widget.onOpenCallTab != null) ...[
                      const SizedBox(height: 24),
                      HkOutlinedButton(
                        label: s.trainingVideosEmptyCta,
                        onPressed: widget.onOpenCallTab,
                      ),
                    ],
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: videos.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, i) => TrainingRowCard(
                    leading: _VideoThumb(url: videos[i].thumbnail),
                    title: videos[i].titleFor(english: s.isEnglish),
                    onTap: () => _play(videos[i]),
                  ),
                ),
        );
      },
    );
  }
}

/// A ট্রেনিং row: white card about 60dp tall, radius 8, light shadow, an
/// 80dp panel on the left and the title at 16sp. Shared by the videos and
/// গাইডলাইন tabs.
class TrainingRowCard extends StatelessWidget {
  const TrainingRowCard({
    super.key,
    required this.leading,
    required this.title,
    required this.onTap,
  });

  final Widget leading;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(HkRadius.card),
        boxShadow: ColorPalette.cardShadow,
      ),
      child: Material(
        color: ColorPalette.surface,
        borderRadius: BorderRadius.circular(HkRadius.card),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: 80, child: leading),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10,),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          title,
                          style: HkText.body.copyWith(fontSize: 16),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Grey gradient panel (or the thumbnail) under a red play icon.
class _VideoThumb extends StatelessWidget {
  const _VideoThumb({this.url});

  final String? url;

  static const _gradient = DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [ColorPalette.gray100, ColorPalette.gray300],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (url != null)
          Image.network(
            url!,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _gradient,
          )
        else
          _gradient,
        const Center(
          child: Icon(Icons.smart_display, size: 32, color: ColorPalette.danger),
        ),
      ],
    );
  }
}
