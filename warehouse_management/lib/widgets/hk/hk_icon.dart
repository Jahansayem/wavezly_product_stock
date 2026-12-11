import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/hk/hk_icons.dart';

export 'package:wavezly/widgets/hk/hk_icons.dart';

/// Draws a Halkhata illustrated icon: `HkIcon(HkIcons.cashbox, size: 36)`.
///
/// Renders `assets/icons/hk/<name>.svg` in its own colours (never tinted).
/// If the SVG can't be loaded, draws the value's Material [HkIcons.fallback]
/// at the same size.
class HkIcon extends StatelessWidget {
  const HkIcon(
    this.icon, {
    super.key,
    this.size,
    this.semanticLabel,
  });

  final HkIcons icon;

  /// Defaults to [HkIcons.defaultSize] (36dp, 96dp for the empty state).
  final double? size;

  /// Defaults to the icon's label from [AppStrings.hkIconLabel].
  final String? semanticLabel;

  /// Colour of the Material fallback.
  static const Color primaryColor = ColorPalette.tealAccent;

  static Future<Set<String>>? _assets;

  // Plain async/await on purpose: once the manifest is cached the bundle
  // returns a SynchronousFuture, whose catchError() never completes.
  static Future<Set<String>> _readManifest() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      return manifest.listAssets().toSet();
    } catch (_) {
      return <String>{};
    }
  }

  /// Whether the SVG for [icon] is bundled (used by the debug gallery).
  static Future<bool> hasArtwork(HkIcons icon) async =>
      (await (_assets ??= _readManifest())).contains(icon.assetPath);

  /// Replaces the bundled-asset list seen by [hasArtwork] (null resets it).
  @visibleForTesting
  static void debugSetAssets(Set<String>? assets) {
    _assets = assets == null ? null : Future.value(assets);
  }

  @override
  Widget build(BuildContext context) {
    final double s = size ?? icon.defaultSize;
    final label =
        semanticLabel ?? AppStrings.maybeOf(context).hkIconLabel(icon);
    return SvgPicture.asset(
      icon.assetPath,
      width: s,
      height: s,
      semanticsLabel: label,
      placeholderBuilder: (_) => SizedBox.square(dimension: s),
      errorBuilder: (_, __, ___) => Icon(
        icon.fallback,
        size: s,
        color: primaryColor,
        semanticLabel: label,
      ),
    );
  }
}
