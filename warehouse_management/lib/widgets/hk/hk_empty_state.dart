import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/services/tutorial_video_service.dart';
import 'package:wavezly/utils/color_palette.dart';

/// Empty list state: a [message], plus, when the `tutorial_videos` table has
/// an active row for [screenKey], a dashed-border tutorial card (thumbnail +
/// "চলুন শিখে নেই কিভাবে এই ফিচারটি কাজ করে") that opens the video.
///
/// Without [screenKey], or with no active row, only the message shows.
class HkEmptyState extends StatefulWidget {
  const HkEmptyState({
    super.key,
    required this.message,
    this.screenKey,
    this.icon,
    this.tutorialService,
    this.onOpenVideo,
  });

  final String message;
  final String? screenKey;

  /// Optional illustration above the message.
  final Widget? icon;

  /// Defaults to [TutorialVideoService.instance].
  final TutorialVideoService? tutorialService;

  /// Defaults to opening the URL in the YouTube app / browser.
  final ValueChanged<TutorialVideo>? onOpenVideo;

  @override
  State<HkEmptyState> createState() => _HkEmptyStateState();
}

class _HkEmptyStateState extends State<HkEmptyState> {
  Future<TutorialVideo?>? _video;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(HkEmptyState old) {
    super.didUpdateWidget(old);
    if (old.screenKey != widget.screenKey) _load();
  }

  void _load() {
    final key = widget.screenKey;
    _video = key == null
        ? null
        : (widget.tutorialService ?? TutorialVideoService.instance)
            .forScreen(key);
  }

  Future<void> _open(TutorialVideo video) async {
    if (widget.onOpenVideo != null) return widget.onOpenVideo!(video);
    final uri = Uri.tryParse(video.youtubeUrl);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.icon != null) ...[widget.icon!, const SizedBox(height: 8)],
          Text(
            widget.message,
            textAlign: TextAlign.center,
            style: HkText.body.copyWith(color: AppTheme.textSecondary),
          ),
          if (_video != null)
            FutureBuilder<TutorialVideo?>(
              future: _video,
              builder: (context, snap) {
                final video = snap.data;
                if (video == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: HkTutorialCard(video: video, onTap: () => _open(video)),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// The dashed-border card that links to a tutorial video.
class HkTutorialCard extends StatelessWidget {
  const HkTutorialCard({super.key, required this.video, required this.onTap});

  final TutorialVideo video;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.maybeOf(context);
    final thumb = video.thumbnailUrl;
    return Semantics(
      button: true,
      label: strings.hkTutorialPrompt,
      excludeSemantics: true,
      child: CustomPaint(
        painter: _DashedBorderPainter(),
        child: Material(
          color: ColorPalette.surface,
          borderRadius: BorderRadius.circular(HkRadius.card),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(HkRadius.card),
            child: Padding(
              padding: const EdgeInsets.all(HkSpace.gap),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      width: 96,
                      height: 54,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (thumb != null && thumb.isNotEmpty)
                            Image.network(
                              thumb,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  const ColoredBox(color: ColorPalette.gray200),
                            )
                          else
                            const ColoredBox(color: ColorPalette.gray200),
                          const Center(
                            child: Icon(Icons.play_circle_fill,
                                size: 28, color: ColorPalette.danger,),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      strings.hkTutorialPrompt,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: HkText.body.copyWith(color: ColorPalette.primary),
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

class _DashedBorderPainter extends CustomPainter {
  static const double dash = 6;
  static const double gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = ColorPalette.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(0.5),
        const Radius.circular(HkRadius.card),
      ),);
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
