import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';

/// An icon button with a drawn [iconSize] (default 22dp) inside a tap area of
/// at least [HkSize.minTap] (48dp).
///
/// With [filled], the icon sits on a 48dp rounded square (radius 12) tinted
/// white at ~35%, which reads as a light tint of the app-bar gradient. Use it
/// for app-bar actions (help, PDF, ⋮). [tooltip] is required: it is both the
/// long-press tooltip and the semantics label.
class HkIconButton extends StatelessWidget {
  const HkIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.iconSize = 22,
    this.filled = false,
    this.color = AppTheme.textPrimary,
    this.backgroundColor,
    this.squareSize = 48,
    this.bold = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double iconSize;
  final bool filled;
  final Color color;

  /// Square colour when [filled]; defaults to white at 35%.
  final Color? backgroundColor;

  /// Drawn square size when [filled] (48–50dp).
  final double squareSize;

  /// Thickens the glyph (Material icons have no bold weight), e.g. for the
  /// app-bar back arrow.
  final bool bold;

  static const double radius = 12;
  static const Color tint = Color(0x59FFFFFF); // white @ 35%

  @override
  Widget build(BuildContext context) {
    final drawn = Icon(
      icon,
      size: iconSize,
      color: color,
      shadows: bold
          ? [
              for (final o in const [
                Offset(0.7, 0),
                Offset(-0.7, 0),
                Offset(0, 0.7),
                Offset(0, -0.7),
              ])
                Shadow(color: color, offset: o),
            ]
          : null,
    );
    final square = filled ? squareSize : HkSize.minTap;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        label: tooltip,
        button: true,
        enabled: onPressed != null,
        excludeSemantics: true,
        child: SizedBox(
          width: square < HkSize.minTap ? HkSize.minTap : square,
          height: square < HkSize.minTap ? HkSize.minTap : square,
          child: Material(
            color: filled ? (backgroundColor ?? tint) : Colors.transparent,
            // Only the filled square is rounded; a bare icon keeps the whole
            // square tap area (a rounded clip would drop taps in the corners).
            shape: filled
                ? RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(radius),
                  )
                : null,
            clipBehavior: filled ? Clip.antiAlias : Clip.none,
            child: InkWell(
              onTap: onPressed,
              child: Center(child: drawn),
            ),
          ),
        ),
      ),
    );
  }
}

/// The app-bar "⋮" menu: an [HkIconButton] (filled square) that opens a
/// [PopupMenuButton]'s menu, so overflow menus look like the other actions.
class HkMenuButton<T> extends StatefulWidget {
  const HkMenuButton({
    super.key,
    required this.itemBuilder,
    this.onSelected,
    this.tooltip,
    this.icon = Icons.more_vert,
    this.filled = true,
  });

  final PopupMenuItemBuilder<T> itemBuilder;
  final PopupMenuItemSelected<T>? onSelected;
  final String? tooltip;
  final IconData icon;
  final bool filled;

  @override
  State<HkMenuButton<T>> createState() => _HkMenuButtonState<T>();
}

class _HkMenuButtonState<T> extends State<HkMenuButton<T>> {
  final _menuKey = GlobalKey<PopupMenuButtonState<T>>();

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      key: _menuKey,
      itemBuilder: widget.itemBuilder,
      onSelected: widget.onSelected,
      enabled: false, // the HkIconButton below opens the menu
      child: HkIconButton(
        icon: widget.icon,
        filled: widget.filled,
        tooltip: widget.tooltip ?? MaterialLocalizations.of(context).showMenuTooltip,
        onPressed: () => _menuKey.currentState?.showButtonMenu(),
      ),
    );
  }
}
