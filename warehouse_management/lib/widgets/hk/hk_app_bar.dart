import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/hk/hk_icon_button.dart';

/// The one app bar of Halkhata: [ColorPalette.appBarGradient], 64dp tall,
/// a bold back arrow (drawn 22dp) in a 48dp tap area at x=8, and the title
/// (20sp bold) starting at x=64. [actions] are usually [HkIconButton]s with
/// `filled: true`.
///
/// The back button shows when the route can pop, or when [onBack] is given.
class HkAppBar extends StatelessWidget implements PreferredSizeWidget {
  const HkAppBar({
    super.key,
    this.title = '',
    this.titleWidget,
    this.actions = const [],
    this.onBack,
    this.showBack,
  });

  final String title;

  /// Replaces the [title] text when a screen needs more than one line (a
  /// subtitle) or an inline search field. Styled with [HkText.title].
  final Widget? titleWidget;
  final List<Widget> actions;

  /// Back action; defaults to `Navigator.maybePop`.
  final VoidCallback? onBack;

  /// Force the back button on or off. Defaults to "can pop or [onBack] set".
  final bool? showBack;

  /// Left edge of the title.
  static const double titleX = 64;

  /// Left edge of the back button's tap area.
  static const double backX = 8;

  @override
  Size get preferredSize => const Size.fromHeight(HkSize.appBar);

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.maybeOf(context);
    final back = showBack ??
        (onBack != null || (ModalRoute.of(context)?.canPop ?? false));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.statusBarStyle,
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: ColorPalette.appBarGradient),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: HkSize.appBar,
            child: Row(
              children: [
                const SizedBox(width: backX),
                SizedBox(
                  width: titleX - backX,
                  child: back
                      ? Align(
                          alignment: Alignment.centerLeft,
                          child: HkIconButton(
                            icon: Icons.arrow_back,
                            iconSize: 22,
                            bold: true,
                            tooltip: strings.hkBack,
                            onPressed:
                                onBack ?? () => Navigator.maybePop(context),
                          ),
                        )
                      : null,
                ),
                Expanded(
                  child: titleWidget != null
                      ? DefaultTextStyle(
                          style: HkText.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          child: titleWidget!,
                        )
                      : Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: HkText.title,
                        ),
                ),
                for (final a in actions) ...[a, const SizedBox(width: 4)],
                const SizedBox(width: 4),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The header of the three bottom tabs (69dp): shop name, the last-backup
/// line with a white "ডাটা ব্যাকআপ" chip, and WhatsApp-support / bell /
/// settings icons drawn 26dp in 48dp tap areas.
class HkHomeHeader extends StatelessWidget implements PreferredSizeWidget {
  const HkHomeHeader({
    super.key,
    required this.shopName,
    required this.lastBackup,
    this.onBackup,
    this.onSupport,
    this.onNotifications,
    this.onSettings,
    this.notificationBadge = 0,
  });

  final String shopName;

  /// Already formatted backup time, e.g. "আজ ১০:৩০".
  final String lastBackup;
  final VoidCallback? onBackup;
  final VoidCallback? onSupport;
  final VoidCallback? onNotifications;
  final VoidCallback? onSettings;

  /// Unread count on the bell; hidden when 0.
  final int notificationBadge;

  static const double iconSize = 26;

  /// Header height for [scaler]: the shop-name line plus a 48dp backup row
  /// (two lines of backup time beside the chip). Grows with the system font
  /// size so nothing is clipped.
  static double heightFor(TextScaler scaler) {
    final name = scaler.scale(20) * _nameHeight;
    final backupText = 2 * scaler.scale(12) * _backupHeight;
    final row = backupText > HkSize.minTap ? backupText : HkSize.minTap;
    // 2dp slack once the font is scaled up, for line-height rounding.
    final h = name + row + (scaler.scale(12) > 12 ? 2 : 0);
    return h > HkSize.homeAppBar ? h : HkSize.homeAppBar;
  }

  // 21dp name line + 48dp backup row = 69dp at 1.0x.
  static const double _nameHeight = 1.05;
  static const double _backupHeight = 1.2;

  @override
  Size get preferredSize => const Size.fromHeight(HkSize.homeAppBar);

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.maybeOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.statusBarStyle,
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: ColorPalette.appBarGradient),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: heightFor(MediaQuery.textScalerOf(context)),
            child: Padding(
              padding: const EdgeInsets.only(left: HkSpace.cardPadding),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          shopName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: HkText.title.copyWith(height: _nameHeight),
                        ),
                        // 48dp row so the chip keeps a full tap height; the
                        // backup time wraps under its label, as in the
                        // reference ("সর্বশেষ ব্যাকআপঃ" / time).
                        ConstrainedBox(
                          constraints:
                              const BoxConstraints(minHeight: HkSize.minTap),
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  strings.hkLastBackup(lastBackup),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: HkText.body.copyWith(
                                    fontSize: 12,
                                    height: _backupHeight,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              _BackupChip(
                                label: strings.dataBackup,
                                onTap: onBackup,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  HkIconButton(
                    icon: Icons.support_agent_outlined,
                    iconSize: iconSize,
                    tooltip: strings.hkWhatsappSupport,
                    onPressed: onSupport,
                  ),
                  Badge(
                    isLabelVisible: notificationBadge > 0,
                    label: Text('$notificationBadge'),
                    offset: const Offset(-8, 6),
                    child: HkIconButton(
                      icon: Icons.notifications_none,
                      iconSize: iconSize,
                      tooltip: strings.hkNotifications,
                      onPressed: onNotifications,
                    ),
                  ),
                  HkIconButton(
                    icon: Icons.settings_outlined,
                    iconSize: iconSize,
                    tooltip: strings.settingsTitle,
                    onPressed: onSettings,
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BackupChip extends StatelessWidget {
  const _BackupChip({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // Drawn ~20dp; the tap area is a full 48dp.
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(
              minHeight: HkSize.minTap, minWidth: HkSize.minTap),
          alignment: Alignment.center,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            decoration: BoxDecoration(
              color: ColorPalette.surface,
              borderRadius: BorderRadius.circular(HkRadius.pill),
            ),
            child: Text(
              label,
              style: HkText.body.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: ColorPalette.primary,
                height: 1.4,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
