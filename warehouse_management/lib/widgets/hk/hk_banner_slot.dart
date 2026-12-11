import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/utils/color_palette.dart';

/// A full-width banner at the top of a tab (radius 8, clipped).
///
/// Shows [asset] when it is bundled. Until then it shows [placeholder], or
/// an amber gradient when that is null. [overlay] is laid over the banner in
/// both cases, e.g. the store URL and status pill on the অনলাইন শপ tab.
class HkBannerSlot extends StatelessWidget {
  const HkBannerSlot({
    super.key,
    required this.height,
    this.asset,
    this.placeholder,
    this.overlay,
    this.onTap,
    this.semanticLabel,
  });

  final double height;

  /// Path under `assets/banners/`; drawn only if present in the manifest.
  final String? asset;
  final Widget? placeholder;
  final Widget? overlay;
  final VoidCallback? onTap;
  final String? semanticLabel;

  static Future<Set<String>>? _assets;

  static Future<Set<String>> _loadAssets() => _assets ??= _readManifest();

  static Future<Set<String>> _readManifest() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      return manifest.listAssets().toSet();
    } catch (_) {
      return <String>{};
    }
  }

  Widget _fallback() =>
      placeholder ??
      const DecoratedBox(
        decoration: BoxDecoration(gradient: ColorPalette.appBarGradient),
      );

  @override
  Widget build(BuildContext context) {
    final Widget art = asset == null
        ? _fallback()
        : FutureBuilder<Set<String>>(
            future: _loadAssets(),
            builder: (context, snap) {
              if (!snap.hasData) return _fallback();
              if (!snap.data!.contains(asset)) return _fallback();
              return Image.asset(asset!, fit: BoxFit.cover);
            },
          );
    return Semantics(
      label: semanticLabel,
      button: onTap != null,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(HkRadius.card),
          child: Stack(
            fit: StackFit.expand,
            children: [
              art,
              if (onTap != null)
                Material(
                  type: MaterialType.transparency,
                  child: InkWell(onTap: onTap),
                ),
              if (overlay != null) overlay!,
            ],
          ),
        ),
      ),
    );
  }
}
