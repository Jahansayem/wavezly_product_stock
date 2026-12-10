import 'package:flutter/material.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/hk/hk_icon.dart';

/// Debug-only gallery of every [HkIcons] value at its drawn size, showing
/// whether the designer's SVG is bundled or the Material fallback is drawn.
/// Opened from Settings only in debug builds.
class HkIconGalleryScreen extends StatelessWidget {
  const HkIconGalleryScreen({super.key});

  static const _kindTitles = {
    HkIconKind.tile: 'Tiles — 36dp on 48dp canvas',
    HkIconKind.appBar: 'App bar — 24dp, single colour',
    HkIconKind.nav: 'Bottom nav — 24dp, outline + filled',
    HkIconKind.empty: 'Empty states — 96dp',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const HkAppBar(title: 'HkIcon gallery (debug)'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final kind in HkIconKind.values) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 8),
              child: Text(
                _kindTitles[kind]!,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: ColorPalette.gray700,
                ),
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final icon in HkIcons.values.where((i) => i.kind == kind))
                  _GalleryEntry(icon: icon),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _GalleryEntry extends StatelessWidget {
  const _GalleryEntry({required this.icon});

  final HkIcons icon;

  @override
  Widget build(BuildContext context) {
    final isEmpty = icon.kind == HkIconKind.empty;
    final canvas = isEmpty ? 120.0 : 48.0;
    return SizedBox(
      key: ValueKey('hk-gallery-${icon.fileName}'),
      width: isEmpty ? 150 : 104,
      child: Column(
        children: [
          Container(
            width: canvas,
            height: canvas,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: ColorPalette.gray50,
              border: Border.all(color: ColorPalette.gray200),
              borderRadius: BorderRadius.circular(8),
            ),
            child: HkIcon(icon),
          ),
          const SizedBox(height: 4),
          Text(
            icon.fileName,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, color: ColorPalette.gray700),
          ),
          FutureBuilder<bool>(
            future: HkIcon.hasArtwork(icon),
            builder: (context, snap) {
              final svg = snap.data ?? false;
              return Text(
                svg ? 'SVG' : 'fallback',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: svg ? ColorPalette.tealDark : ColorPalette.navOrange,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
