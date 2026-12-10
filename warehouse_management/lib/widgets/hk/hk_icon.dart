import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/hk/hk_icons.dart';

export 'package:wavezly/widgets/hk/hk_icons.dart';

/// Draws a Halkhata icon: `HkIcon(HkIcons.cashbox, size: 36)`.
///
/// Loads `assets/icons/hk/<name>.svg` when it is bundled. Until the designer
/// delivers it, draws [HkIcons.fallback] at the same size in the app's
/// primary colour, so screens work before the artwork arrives.
class HkIcon extends StatelessWidget {
  const HkIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
  });

  final HkIcons icon;

  /// Defaults to the icon kind's drawn size (tile 36, app bar/nav 24, empty 96).
  final double? size;

  /// Fallback colour, and the tint of single-colour (app bar, nav) SVGs.
  /// Multi-colour SVGs are never tinted.
  final Color? color;

  final String? semanticLabel;

  /// App primary colour used for fallbacks when [color] is null.
  static const Color primaryColor = ColorPalette.tealAccent;

  static Future<Set<String>>? _assets;
  static Set<String>? _resolvedAssets;

  static Future<Set<String>> _loadAssets() => _assets ??= _readManifest();

  // Plain async/await on purpose: once the manifest is cached the bundle
  // returns a SynchronousFuture, whose catchError() never completes.
  static Future<Set<String>> _readManifest() async {
    Set<String> set;
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      set = manifest.listAssets().toSet();
    } catch (_) {
      set = <String>{};
    }
    return _resolvedAssets = set;
  }

  /// Whether the SVG for [icon] is bundled, once the manifest has loaded.
  static Future<bool> hasArtwork(HkIcons icon) async =>
      (await _loadAssets()).contains(icon.assetPath);

  /// Replaces the bundled-asset list (null resets to the real manifest).
  @visibleForTesting
  static void debugSetAssets(Set<String>? assets) {
    _resolvedAssets = assets;
    _assets = assets == null ? null : Future.value(assets);
  }

  @override
  Widget build(BuildContext context) {
    final double s = size ?? icon.kind.defaultSize;
    final resolved = _resolvedAssets;
    if (resolved != null) return _build(resolved, s);
    return FutureBuilder<Set<String>>(
      future: _loadAssets(),
      builder: (context, snap) =>
          snap.hasData ? _build(snap.data!, s) : SizedBox.square(dimension: s),
    );
  }

  Widget _build(Set<String> assets, double s) {
    if (!assets.contains(icon.assetPath)) {
      return Icon(
        icon.fallback,
        size: s,
        color: color ?? primaryColor,
        semanticLabel: semanticLabel,
      );
    }
    final singleColour =
        icon.kind == HkIconKind.appBar || icon.kind == HkIconKind.nav;
    return SvgPicture.asset(
      icon.assetPath,
      width: s,
      height: s,
      semanticsLabel: semanticLabel,
      colorFilter: singleColour && color != null
          ? ColorFilter.mode(color!, BlendMode.srcIn)
          : null,
    );
  }
}
