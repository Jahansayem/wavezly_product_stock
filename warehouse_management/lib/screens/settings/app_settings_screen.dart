import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/features/auth/screens/pin_verification_screen.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/screens/category_creation_screen.dart';
import 'package:wavezly/screens/main_navigation.dart';
import 'package:wavezly/screens/recycle_bin_screen.dart';
import 'package:wavezly/screens/settings/payment_qr_screen.dart';
import 'package:wavezly/screens/settings/shop_switcher_screen.dart';
import 'package:wavezly/services/app_lock_service.dart';
import 'package:wavezly/services/app_reset_service.dart';
import 'package:wavezly/services/business_profile_service.dart';
import 'package:wavezly/services/currency_settings.dart';
import 'package:wavezly/services/dashboard_service.dart';
import 'package:wavezly/services/data_export_service.dart';
import 'package:wavezly/sync/sync_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';

/// হালখাতা app settings: QR, categories, decimals, currency, app lock, shop
/// switch, backup, Excel download, recycle bin and app reset.
class AppSettingsScreen extends StatelessWidget {
  const AppSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: HkAppBar(title: AppStrings.of(context).halkhataAppSettings),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              HkSpace.screenMargin, 16, HkSpace.screenMargin, 24),
          children: const [AppSettingsItems()],
        ),
      ),
    );
  }
}

/// The app settings sections, with their actions. Shown by
/// [AppSettingsScreen] and inline, [dense], in the Settings page when its
/// "হালখাতা অ্যাপ সেটিংস" row is expanded.
class AppSettingsItems extends StatefulWidget {
  const AppSettingsItems({super.key, this.dense = false});

  /// Compact rows without subtitles, for the inline panel.
  final bool dense;

  @override
  State<AppSettingsItems> createState() => _AppSettingsItemsState();
}

class _AppSettingsItemsState extends State<AppSettingsItems> {
  final SyncService _syncService = SyncService();
  final DashboardService _dashboardService = DashboardService();
  final AppLockService _appLock = AppLockService.instance;

  bool _isAppLockEnabled = false;
  bool _isBackingUp = false;
  bool _isExporting = false;

  AppStrings get _strings => AppStrings.of(context);

  @override
  void initState() {
    super.initState();
    _isAppLockEnabled = _appLock.isEnabled;
    BusinessProfileService.instance.activeNotifier.addListener(_onShopChanged);
  }

  @override
  void dispose() {
    BusinessProfileService.instance.activeNotifier
        .removeListener(_onShopChanged);
    super.dispose();
  }

  void _onShopChanged() {
    if (mounted) setState(() {});
  }

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  void _openPaymentQr() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PaymentQrScreen()),
    );
  }

  void _openCustomCategory() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const CategoryCreationScreen(kind: CategoryKind.product),
      ),
    );
  }

  Future<void> _chooseDecimals() async {
    final strings = _strings;
    final current = CurrencySettings.decimals.value;
    final selected = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                strings.decimalSheetTitle,
                style: _headingStyle(fontSize: 18),
              ),
              const SizedBox(height: 16),
              for (final places in CurrencySettings.allowedDecimals) ...[
                _OptionTile(
                  label: strings.decimalPlacesLabel(places),
                  // Preview built locally: formatTaka ignores this setting.
                  trailing:
                      '${NumberFormatter.formatToBengali(1234.56, decimals: places)} ৳',
                  selected: places == current,
                  onTap: () => Navigator.of(sheetContext).pop(places),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
    if (selected == null || selected == current) return;
    await CurrencySettings.setDecimals(selected);
    if (!mounted) return;
    setState(() {});
    _showSnack(_strings.decimalSaved, ColorPalette.emerald600);
  }

  Future<void> _toggleAppLock(bool enable) async {
    if (enable) {
      // Ask for the PIN once before turning the lock on, so the user knows
      // which PIN will unlock the app (and that it is cached for offline).
      final hash = await _appLock.cachedPinHash() ??
          await _appLock.refreshPinHashFromServer();
      if (!mounted) return;
      if (hash == null) {
        _showSnack(_strings.appLockNoPin, ColorPalette.mandy);
        return;
      }
      final confirmed = await AppLockService.instance.runWithoutLock(
        () => Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) =>
                const PinVerificationScreen.appLock(cancellable: true),
          ),
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    try {
      final result = await _appLock.setEnabled(enable);
      if (!mounted) return;
      if (result == AppLockToggleResult.noPin) {
        _showSnack(_strings.appLockNoPin, ColorPalette.mandy);
        return;
      }
      setState(() => _isAppLockEnabled = enable);
      _showSnack(
        enable
            ? _strings.appLockEnabledMessage
            : _strings.appLockDisabledMessage,
        ColorPalette.nileBlue,
      );
    } catch (_) {
      if (mounted) _showSnack(_strings.appLockSaveFailed, ColorPalette.mandy);
    }
  }

  Future<void> _openShopSwitcher() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ShopSwitcherScreen()),
    );
    if (mounted) setState(() {});
  }

  Future<void> _backupData() async {
    if (_isBackingUp) return;
    final strings = _strings;

    final status = await _syncService.getSyncStatus();
    if (!mounted) return;
    if (status['is_syncing'] as bool? ?? false) {
      _showSnack(strings.backupInProgress, ColorPalette.nileBlue);
      return;
    }

    setState(() => _isBackingUp = true);
    final result = await _syncService.backupAllData();
    if (!mounted) return;
    setState(() => _isBackingUp = false);

    if (!result.success) {
      _showSnack(
        result.error == 'Device is offline'
            ? strings.backupOffline
            : strings.backupFailed,
        ColorPalette.mandy,
      );
      return;
    }

    await _dashboardService.saveLastBackupTime(DateTime.now());
    if (!mounted) return;
    _showSnack(
      result.syncedCount > 0
          ? strings.backupSuccessCount(result.syncedCount)
          : strings.backupSuccessNoChanges,
      ColorPalette.emerald600,
    );
  }

  Future<void> _downloadData() async {
    if (_isExporting) return;
    final strings = _strings;
    setState(() => _isExporting = true);
    _showSnack(strings.dataDownloadPreparing, ColorPalette.nileBlue);
    try {
      await DataExportService().exportAndShare(
        shopName: BusinessProfileService.instance.activeShopName,
      );
    } catch (e) {
      debugPrint('Data export failed: $e');
      if (mounted) _showSnack(strings.dataDownloadFailed, ColorPalette.mandy);
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  void _openRecycleBin() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const RecycleBinScreen()),
    );
  }

  Future<void> _resetApp() async {
    final strings = _strings;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const _ResetConfirmDialog(),
    );
    if (confirmed != true || !mounted) return;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(strings.appResetting, style: _bodyStyle()),
              ),
            ],
          ),
        ),
      ),
    );

    final outcome = await AppResetService().resetActiveShop();
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop(); // progress dialog

    switch (outcome) {
      case AppResetOutcome.done:
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainNavigation()),
          (route) => false,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: ColorPalette.emerald600,
            content: Text(
              strings.appResetDone,
              style: _bodyStyle(color: Colors.white, weight: FontWeight.w600),
            ),
          ),
        );
        break;
      case AppResetOutcome.offline:
        _showSnack(strings.appResetOffline, ColorPalette.mandy);
        break;
      case AppResetOutcome.noShop:
      case AppResetOutcome.failed:
        _showSnack(strings.appResetFailed, ColorPalette.mandy);
        break;
    }
  }

  void _showSnack(String message, Color color) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: color,
          content: Text(
            message,
            style: _bodyStyle(color: Colors.white, weight: FontWeight.w600),
          ),
        ),
      );
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final strings = _strings;
    final shopName = BusinessProfileService.instance.activeShopName;

    return _DenseScope(
      dense: widget.dense,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Section(title: strings.settingsGeneralSection, children: [
            _SettingsRow(
              icon: Icons.qr_code_2_rounded,
              label: strings.bkashNagadQr,
              subtitle: strings.bkashNagadQrSubtitle,
              onTap: _openPaymentQr,
            ),
            _SettingsRow(
              icon: Icons.grid_view_rounded,
              label: strings.customCategory,
              subtitle: strings.customCategorySubtitle,
              onTap: _openCustomCategory,
            ),
            ValueListenableBuilder<int>(
              // TODO(F-later): amounts use formatTaka and ignore this setting.
              valueListenable: CurrencySettings.decimals,
              builder: (_, places, __) => _SettingsRow(
                icon: Icons.tag_rounded,
                label: strings.decimalPoint,
                trailingText: strings.decimalPlacesLabel(places),
                onTap: _chooseDecimals,
              ),
            ),
            _SettingsRow(
              icon: Icons.currency_exchange_rounded,
              label: strings.currency,
              subtitle: strings.currencyReadOnly,
              trailingText:
                  '${CurrencySettings.currencyCode} | ${CurrencySettings.currencySymbol}',
            ),
          ]),
          _Section(title: strings.settingsSecuritySection, children: [
            _SettingsRow(
              icon: Icons.lock_outline_rounded,
              label: strings.appLock,
              subtitle: strings.appLockSubtitle,
              onTap: () => _toggleAppLock(!_isAppLockEnabled),
              trailing: Switch.adaptive(
                value: _isAppLockEnabled,
                activeThumbColor: ColorPalette.blue600,
                onChanged: _toggleAppLock,
              ),
            ),
            _SettingsRow(
              icon: Icons.storefront_rounded,
              label: strings.switchShop,
              subtitle: shopName,
              onTap: _openShopSwitcher,
            ),
          ]),
          _Section(title: strings.settingsDataSection, children: [
            _SettingsRow(
              icon: Icons.cloud_upload_rounded,
              label: strings.dataBackup,
              subtitle: strings.dataBackupSubtitle,
              onTap: _backupData,
              trailing: _isBackingUp ? const _Spinner() : null,
            ),
            _SettingsRow(
              icon: Icons.file_download_outlined,
              label: strings.dataDownload,
              subtitle: strings.dataDownloadSubtitle,
              onTap: _downloadData,
              trailing: _isExporting ? const _Spinner() : null,
            ),
            _SettingsRow(
              icon: Icons.delete_outline_rounded,
              label: strings.recycleBin,
              subtitle: strings.recycleBinSubtitle,
              onTap: _openRecycleBin,
            ),
          ]),
          _Section(title: strings.settingsDangerSection, children: [
            _SettingsRow(
              icon: Icons.restart_alt_rounded,
              label: strings.appReset,
              subtitle: strings.appResetSubtitle,
              onTap: _resetApp,
              destructive: true,
            ),
          ]),
        ],
      ),
    );
  }
}

/// Tells [_Section] and [_SettingsRow] to draw compactly.
class _DenseScope extends InheritedWidget {
  const _DenseScope({required this.dense, required super.child});

  final bool dense;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_DenseScope>()?.dense ?? false;

  @override
  bool updateShouldNotify(_DenseScope oldWidget) => dense != oldWidget.dense;
}

/// Typed confirmation for অ্যাপ রিসেট: the button only enables once the
/// user has typed RESET or রিসেট.
class _ResetConfirmDialog extends StatefulWidget {
  const _ResetConfirmDialog();

  @override
  State<_ResetConfirmDialog> createState() => _ResetConfirmDialogState();
}

class _ResetConfirmDialogState extends State<_ResetConfirmDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final valid = AppResetService.isConfirmationValid(_controller.text);
    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: ColorPalette.red600),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              strings.appResetTitle,
              style: _headingStyle(fontSize: 18, color: ColorPalette.red600),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(strings.appResetWarning, style: _bodyStyle()),
          const SizedBox(height: 16),
          Text(
            strings.appResetTypeToConfirm,
            style: _bodyStyle(weight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('app_reset_confirm_field'),
            controller: _controller,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'RESET',
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(strings.cancel, style: _bodyStyle()),
        ),
        FilledButton(
          key: const Key('app_reset_confirm_button'),
          onPressed: valid ? () => Navigator.of(context).pop(true) : null,
          style: FilledButton.styleFrom(
            backgroundColor: ColorPalette.red600,
            disabledBackgroundColor: ColorPalette.red100,
          ),
          child: Text(
            strings.reset,
            style: _bodyStyle(color: Colors.white, weight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final dense = _DenseScope.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: dense ? 8 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: _bodyStyle(
                  fontSize: 12,
                  weight: FontWeight.w700,
                  color: ColorPalette.gray500,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Divider(
                  thickness: 1,
                  height: 1,
                  color: ColorPalette.gray300,
                ),
              ),
            ],
          ),
          SizedBox(height: dense ? 4 : 10),
          ...children,
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.label,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.trailingText,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final String? trailingText;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final dense = _DenseScope.of(context);
    final accent = destructive ? ColorPalette.red600 : ColorPalette.blue600;
    final Widget trailingWidget;
    if (trailing != null) {
      trailingWidget = trailing!;
    } else if (trailingText != null) {
      trailingWidget = Text(
        trailingText!,
        style: _bodyStyle(
          fontSize: 12,
          weight: FontWeight.w600,
          color: ColorPalette.gray500,
        ),
      );
    } else if (onTap != null) {
      trailingWidget = Icon(
        Icons.arrow_forward_ios_rounded,
        size: 14,
        color: destructive ? ColorPalette.red500 : ColorPalette.gray400,
      );
    } else {
      trailingWidget = const SizedBox.shrink();
    }

    if (dense) {
      // Inline panel: flat 48dp rows, 24dp icon, no subtitle.
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(HkRadius.card),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: HkSize.minTap),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                Icon(icon, size: 22, color: accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: HkText.body.copyWith(
                      color: destructive
                          ? ColorPalette.red600
                          : ColorPalette.gray700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                trailingWidget,
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: ColorPalette.gray200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: destructive
                        ? ColorPalette.red100
                        : accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 18, color: accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: _bodyStyle(
                          weight: FontWeight.w700,
                          color: destructive
                              ? ColorPalette.red600
                              : ColorPalette.gray700,
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: _bodyStyle(
                            fontSize: 12,
                            color: destructive
                                ? ColorPalette.red500
                                : ColorPalette.gray500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                trailingWidget,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.label,
    required this.trailing,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String trailing;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? ColorPalette.blue600 : ColorPalette.gray200,
              width: selected ? 1.5 : 1,
            ),
            color: selected
                ? ColorPalette.blue600.withValues(alpha: 0.06)
                : Colors.white,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: _bodyStyle(weight: FontWeight.w700),
                ),
              ),
              Text(
                trailing,
                style: _bodyStyle(color: ColorPalette.gray500),
              ),
              if (selected) ...[
                const SizedBox(width: 10),
                const Icon(
                  Icons.check_circle_rounded,
                  color: ColorPalette.blue600,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
  }
}

TextStyle _headingStyle({
  required double fontSize,
  Color color = ColorPalette.gray800,
}) {
  return GoogleFonts.notoSansBengali(
    fontSize: fontSize,
    fontWeight: FontWeight.w700,
    color: color,
    height: 1.1,
  );
}

TextStyle _bodyStyle({
  double fontSize = 14,
  FontWeight weight = FontWeight.w500,
  Color color = ColorPalette.gray700,
}) {
  return GoogleFonts.notoSansBengali(
    fontSize: fontSize,
    fontWeight: weight,
    color: color,
    height: 1.2,
  );
}
