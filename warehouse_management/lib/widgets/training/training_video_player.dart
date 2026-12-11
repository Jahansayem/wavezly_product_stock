import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/services/tutorial_video_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

/// Opens [video] in the YouTube app or the browser. Returns true if it opened.
Future<bool> openVideoExternally(TutorialVideo video) async {
  final uri = video.watchUri;
  if (uri == null) return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// Plays [video] in a rounded black dialog (9:16 for portrait videos,
/// otherwise 16:9) with autoplay and a × to close. If the embedded player
/// cannot play it, the dialog closes and the video opens in YouTube instead.
Future<void> showTrainingVideo(BuildContext context, TutorialVideo video) async {
  final id = video.videoId;
  if (id == null) {
    await openVideoExternally(video);
    return;
  }
  final failed = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black87,
    builder: (_) => TrainingVideoDialog(video: video, videoId: id),
  );
  if (failed == true) await openVideoExternally(video);
}

/// The player dialog. Pops `true` when the embedded player failed.
class TrainingVideoDialog extends StatefulWidget {
  const TrainingVideoDialog({
    super.key,
    required this.video,
    required this.videoId,
  });

  final TutorialVideo video;
  final String videoId;

  @override
  State<TrainingVideoDialog> createState() => _TrainingVideoDialogState();
}

class _TrainingVideoDialogState extends State<TrainingVideoDialog> {
  late final YoutubePlayerController _controller;
  StreamSubscription<YoutubePlayerValue>? _sub;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _controller = YoutubePlayerController.fromVideoId(
      videoId: widget.videoId,
      autoPlay: true,
      params: const YoutubePlayerParams(
        showFullscreenButton: true,
        strictRelatedVideos: true,
      ),
    );
    _sub = _controller.stream.listen((value) {
      if (value.error != YoutubeError.none) _close(failed: true);
    });
  }

  void _close({bool failed = false}) {
    if (_closing || !mounted) return;
    _closing = true;
    Navigator.of(context).pop(failed);
  }

  @override
  void dispose() {
    _sub?.cancel();
    _controller.pauseVideo().catchError((_) {});
    _controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ratio = widget.video.isVertical ? 9 / 16 : 16 / 9;
    return Dialog(
      backgroundColor: Colors.black,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          // A portrait video is limited by the screen height.
          var width = box.maxWidth;
          final maxHeight = MediaQuery.sizeOf(context).height * 0.8 - 64;
          if (width / ratio > maxHeight) width = maxHeight * ratio;
          return SizedBox(
            width: width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The × sits on a black strip above the video: Flutter
                // widgets can't reliably draw over the player's WebView.
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    tooltip:
                        MaterialLocalizations.of(context).closeButtonTooltip,
                    onPressed: _close,
                    icon: const Icon(
                      Icons.close,
                      size: 26,
                      color: ColorPalette.surface,
                    ),
                  ),
                ),
                YoutubePlayer(
                  controller: _controller,
                  aspectRatio: ratio,
                  backgroundColor: Colors.black,
                  autoFullScreen: false,
                ),
                const SizedBox(height: 16),
              ],
            ),
          );
        },
      ),
    );
  }
}
