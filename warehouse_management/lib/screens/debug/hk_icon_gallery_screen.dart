import 'package:flutter/material.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/widgets/hk/hk_icon.dart';

/// Debug-only gallery of every [HkIcons] value at 34dp and 40dp, on a white
/// card on the grey canvas. A red "fallback" tag marks an icon whose SVG is
/// not bundled. Opened from Settings only in debug builds; the app-bar
/// button opens Flutter's licence page (Fluent Emoji MIT notice).
class HkIconGalleryScreen extends StatelessWidget {
  const HkIconGalleryScreen({super.key});

  static const List<double> sizes = [34, 40];

  Future<int> _bundledCount() async {
    var n = 0;
    for (final i in HkIcons.values) {
      if (await HkIcon.hasArtwork(i)) n++;
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorPalette.canvas,
      appBar: HkAppBar(
        title: 'HkIcon gallery (debug)',
        actions: [
          HkIconButton(
            icon: Icons.description_outlined,
            tooltip: 'Licences',
            onPressed: () => showLicensePage(context: context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          FutureBuilder<int>(
            future: _bundledCount(),
            builder: (context, snap) => Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(
                snap.hasData
                    ? '${snap.data}/${HkIcons.values.length} SVG · '
                        'Fluent Emoji Flat · 34dp + 40dp'
                    : '…',
                key: const ValueKey('hk-gallery-count'),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: ColorPalette.gray700,
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              color: ColorPalette.surface,
              borderRadius: BorderRadius.circular(8),
              boxShadow: ColorPalette.cardShadow,
            ),
            child: LayoutBuilder(
              builder: (context, c) {
                final w = c.maxWidth / 4;
                return Wrap(
                  children: [
                    for (final icon in HkIcons.values)
                      _GalleryEntry(icon: icon, width: w),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _GalleryEntry extends StatelessWidget {
  const _GalleryEntry({required this.icon, required this.width});

  final HkIcons icon;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: ValueKey('hk-gallery-${icon.fileName}'),
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final s in HkIconGalleryScreen.sizes) ...[
                  HkIcon(icon, size: s),
                  if (s != HkIconGalleryScreen.sizes.last)
                    const SizedBox(width: 4),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Text(
              icon.fileName,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(fontSize: 10, color: ColorPalette.gray700),
            ),
            FutureBuilder<bool>(
              future: HkIcon.hasArtwork(icon),
              builder: (context, snap) => snap.data == false
                  ? const Text(
                      'fallback',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: ColorPalette.danger,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
