import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wavezly/features/auth/screens/login_screen.dart';
import 'package:wavezly/functions/confirm_dialog.dart';
import 'package:wavezly/localization/app_locale_controller.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/billing_entitlement.dart';
import 'package:wavezly/models/user_profile.dart';
import 'package:wavezly/screens/app_training_screen.dart';
import 'package:wavezly/screens/cash_counter_screen.dart';
import 'package:wavezly/screens/debug/hk_icon_gallery_screen.dart';
import 'package:wavezly/screens/help_support_screen.dart';
import 'package:wavezly/screens/marketing/marketing_screen.dart';
import 'package:wavezly/screens/profile_edit_screen.dart';
import 'package:wavezly/screens/settings/app_settings_screen.dart';
import 'package:wavezly/screens/settings/business_card_screen.dart';
import 'package:wavezly/screens/settings/shop_switcher_screen.dart';
import 'package:wavezly/screens/subscription_screen.dart';
import 'package:wavezly/services/auth_service.dart';
import 'package:wavezly/services/billing_access_service.dart';
import 'package:wavezly/services/business_profile_service.dart';
import 'package:wavezly/services/currency_settings.dart';
import 'package:wavezly/services/sms_marketing_service.dart';
import 'package:wavezly/services/user_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/services/popup_coordinator.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/utils/profile_display.dart';
import 'package:wavezly/utils/support_launcher.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();
  final BillingAccessService _billingAccessService =
      BillingAccessService.instance;

  UserProfile? _currentUser;
  String? _shopName;
  BillingEntitlement? _entitlement;

  /// SMS / minute credits; null when the backend could not be read, and
  /// then the credit rows are hidden.
  SmsBalance? _smsBalance;

  /// Expanded ⌄ rows, by label.
  final Set<String> _expanded = <String>{};
  bool _isProfileLoading = true;
  bool _isLoggingOut = false;

  AppStrings get _strings => AppStrings.of(context);
  AppLocaleController get _localeController => AppLocaleController.instance;
  String get _helpSupportLabel =>
      _strings.isEnglish ? 'Help & Support' : 'হেল্প & সাপোর্ট';

  Future<void> _showLanguageSelector() async {
    final strings = _strings;
    final selectedCode = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        final currentCode = _localeController.languageCode;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.languageSheetTitle,
                  style: _headingStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: ColorPalette.gray800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.languageSheetSubtitle,
                  style: _bodyStyle(color: ColorPalette.gray500),
                ),
                const SizedBox(height: 16),
                _buildLanguageOption(
                  context: context,
                  languageCode: 'bn',
                  label: strings.bangla,
                  isSelected: currentCode == 'bn',
                ),
                const SizedBox(height: 12),
                _buildLanguageOption(
                  context: context,
                  languageCode: 'en',
                  label: strings.english,
                  isSelected: currentCode == 'en',
                ),
              ],
            ),
          ),
        );
      },
    );

    if (selectedCode == null ||
        selectedCode == _localeController.languageCode) {
      return;
    }

    await _localeController.setLanguageCode(selectedCode);
    if (!mounted) return;
    setState(() {});
  }

  Widget _buildLanguageOption({
    required BuildContext context,
    required String languageCode,
    required String label,
    required bool isSelected,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => Navigator.of(context).pop(languageCode),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? ColorPalette.blue600 : ColorPalette.gray200,
              width: isSelected ? 1.5 : 1,
            ),
            color: isSelected
                ? ColorPalette.blue600.withValues(alpha: 0.06)
                : Colors.white,
          ),
          child: Row(
            children: [
              Icon(
                Icons.translate_rounded,
                color: isSelected ? ColorPalette.blue600 : ColorPalette.gray500,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: _bodyStyle(
                    fontWeight: FontWeight.w700,
                    color: ColorPalette.gray800,
                  ),
                ),
              ),
              if (isSelected)
                const Icon(
                  Icons.check_circle_rounded,
                  color: ColorPalette.blue600,
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<_SettingsAction> get _localizedAppSettings => [
        _SettingsAction(
          label: _strings.halkhataAppSettings,
          icon: Icons.phone_android_rounded,
          iconColor: ColorPalette.primary,
          kind: _RowKind.expand,
          expanded: const AppSettingsItems(dense: true),
        ),
        _SettingsAction(
          label: _strings.subscription,
          icon: Icons.workspace_premium_rounded,
          iconColor: ColorPalette.appBarEnd,
          onTap: _openSubscription,
        ),
        _SettingsAction(
          label: _strings.webApp,
          icon: Icons.language_rounded,
          iconColor: ColorPalette.primary,
          kind: _RowKind.expand,
          expanded: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Text(
              _strings.comingSoonBody(_strings.webApp),
              style: HkText.body.copyWith(color: ColorPalette.gray500),
            ),
          ),
        ),
        _SettingsAction(
          label: _strings.appTraining,
          icon: Icons.play_circle_outline_rounded,
          iconColor: ColorPalette.primary,
          onTap: _openAppTraining,
        ),
        _SettingsAction(
          label: _strings.language,
          icon: Icons.translate_rounded,
          iconColor: ColorPalette.primary,
          onTap: _showLanguageSelector,
          kind: _RowKind.value,
          trailingText:
              _strings.currentLanguageLabel(_localeController.languageCode),
        ),
        _SettingsAction(
          label: _strings.currency,
          icon: Icons.currency_exchange_rounded,
          iconColor: ColorPalette.primary,
          kind: _RowKind.value,
          trailingText:
              '${CurrencySettings.currencyCode} | ${CurrencySettings.currencySymbol}',
        ),
        _SettingsAction(
          label: _strings.businessCard,
          icon: Icons.badge_outlined,
          iconColor: ColorPalette.primary,
          onTap: _openBusinessCard,
        ),
        _SettingsAction(
          label: _strings.cashCounter,
          icon: Icons.calculate_rounded,
          iconColor: ColorPalette.emerald600,
          onTap: _openCashCounter,
        ),
        _SettingsAction(
          label: _strings.addShortcut,
          icon: Icons.add_box_outlined,
          iconColor: ColorPalette.primary,
          onTap: () => _showComingSoon(_strings.addShortcut),
        ),
      ];

  List<_SettingsAction> get _localizedOtherSettings => [
        _SettingsAction(
          label: _helpSupportLabel,
          icon: Icons.support_agent_rounded,
          iconColor: ColorPalette.primary,
          onTap: _openHelpSupport,
        ),
        _SettingsAction(
          label: _strings.featureRequest,
          icon: Icons.lightbulb_outline_rounded,
          iconColor: ColorPalette.primary,
          onTap: () => _showComingSoon(_strings.featureRequest),
        ),
        _SettingsAction(
          label: _strings.growthPartner,
          icon: Icons.groups_2_outlined,
          iconColor: ColorPalette.primary,
          onTap: () => _showComingSoon(_strings.growthPartner),
        ),
        _SettingsAction(
          label: _strings.facebookCommunity,
          icon: Icons.facebook_rounded,
          iconColor: ColorPalette.primary,
          onTap: () => _showComingSoon(_strings.facebookCommunity),
        ),
      ];

  Future<void> _debugPopupAction(
    Future<void> Function() action,
    String message,
  ) async {
    await action();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _handleLocalizedLogout() async {
    showConfirmDialog(
      context,
      _strings.logoutConfirmation,
      _strings.no,
      _strings.yes,
      () => Navigator.of(context).pop(),
      () async {
        Navigator.of(context).pop();

        if (!mounted) return;
        setState(() => _isLoggingOut = true);

        try {
          await _authService.signOut().timeout(
            const Duration(seconds: 8),
            onTimeout: () {
              throw TimeoutException('Logout request timed out');
            },
          );

          if (!mounted) return;

          await Future.delayed(const Duration(milliseconds: 500));
          if (!mounted) return;

          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const LoginScreen()),
            (route) => false,
          );
        } on TimeoutException {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: ColorPalette.mandy,
              content: Text(
                _strings.logoutTimeout,
                style: _bodyStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          );
        } catch (_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: ColorPalette.mandy,
              content: Text(
                _strings.logoutFailed,
                style: _bodyStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          );
        } finally {
          if (mounted) {
            setState(() => _isLoggingOut = false);
          }
        }
      },
    );
  }

  Widget _buildLocalizedProfileSection() {
    final infoColor =
        _isProfileLoading ? ColorPalette.gray400 : ColorPalette.gray600;

    return Row(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: ColorPalette.canvas,
            borderRadius: BorderRadius.circular(HkRadius.card),
          ),
          clipBehavior: Clip.antiAlias,
          alignment: Alignment.center,
          child: _isProfileLoading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                )
              : _avatarUrl != null
                  ? CachedNetworkImage(
                      imageUrl: _avatarUrl!,
                      width: 64,
                      height: 64,
                      fit: BoxFit.cover,
                      placeholder: (context, _) => _buildAvatarFallback(),
                      errorWidget: (context, _, __) => _buildAvatarFallback(),
                    )
                  : _buildAvatarFallback(),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: HkText.body.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _displayRole,
                style: HkText.body.copyWith(
                  fontSize: 12,
                  color: ColorPalette.gray500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _displayPhone,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: HkText.body.copyWith(fontSize: 16, color: infoColor),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 108,
          child: HkOutlinedButton(
            label: _strings.edit,
            onPressed: _openProfileEdit,
            dense: true,
            textStyle: HkText.button.copyWith(fontSize: 14),
          ),
        ),
      ],
    );
  }

  Widget _buildLocalizedProfileStatusCard() {
    final completion = _profileCompletion;
    final percent = (completion * 100).round();
    final percentLabel = _strings.isEnglish
        ? '$percent %'
        : '${NumberFormatter.formatIntToBengali(percent)} %';
    final percentColor =
        completion >= 1 ? ColorPalette.success : ColorPalette.danger;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(HkRadius.pill),
          child: LinearProgressIndicator(
            value: completion,
            minHeight: 6,
            backgroundColor: ColorPalette.gray200,
            valueColor:
                const AlwaysStoppedAnimation<Color>(ColorPalette.appBarEnd),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                _strings.profileStatus,
                style: HkText.body.copyWith(fontSize: 16),
              ),
            ),
            Text(
              percentLabel,
              style: HkText.body.copyWith(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: percentColor,
              ),
            ),
          ],
        ),
        InkWell(
          onTap: _openProfileEdit,
          // Text link with a full 48dp tap height.
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: HkSize.minTap),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _strings.completeProfileForCard,
                style: HkText.body.copyWith(
                  fontSize: 13,
                  color: ColorPalette.primary,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The date access ends, or null when the backend has none.
  DateTime? get _subscriptionEndDate {
    final e = _entitlement;
    if (e == null) return null;
    if (e.isTrialing && e.trialEndsAt != null) return e.trialEndsAt;
    if (e.isGrace && e.graceEndsAt != null) return e.graceEndsAt;
    return e.subscriptionEndsAt ?? e.trialEndsAt ?? e.graceEndsAt;
  }

  String _formatEndDate(DateTime date) {
    final local = date.toLocal();
    return _strings.isEnglish
        ? DateFormat('d MMMM yyyy', 'en').format(local)
        : NumberFormatter.formatBanglaDateFull(local);
  }

  Widget _buildLocalizedSubscriptionCard() {
    final endDate = _subscriptionEndDate;
    final headline = endDate != null
        ? _formatEndDate(endDate)
        : _billingAccessService.buildSubscriptionSummary(_strings) ??
            _strings.subscriptionPending;
    final readOnly = _entitlement?.readOnly == true;
    final balance = _smsBalance;
    final supportContact = (_entitlement?.supportContact ?? '').trim();

    return DecoratedBox(
      decoration: BoxDecoration(
        color: ColorPalette.surface,
        borderRadius: BorderRadius.circular(HkRadius.card),
        boxShadow: ColorPalette.cardShadow,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: _openSubscription,
          borderRadius: BorderRadius.circular(HkRadius.card),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(HkSpace.cardPadding),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: ColorPalette.yellow50,
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.workspace_premium_rounded,
                    color:
                        readOnly ? ColorPalette.danger : ColorPalette.appBarEnd,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _strings.subscription,
                        style: HkText.body.copyWith(
                          fontSize: 16,
                          color: ColorPalette.gray500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        headline,
                        style: HkText.body.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: readOnly
                              ? ColorPalette.danger
                              : AppTheme.textPrimary,
                        ),
                      ),
                      if (supportContact.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        GestureDetector(
                          onTap: _openBillingSupport,
                          child: Text(
                            supportContact,
                            style: HkText.body.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: ColorPalette.primary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (balance != null)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildCreditRow(
                        icon: Icons.call_outlined,
                        label: _strings.minutesCount(balance.minutes),
                        onTap: _openMarketing,
                      ),
                      _buildCreditRow(
                        icon: Icons.sms_outlined,
                        label: _strings.smsCount(balance.sms),
                        onTap: _openMarketing,
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// One credit line of the subscription card: 24dp icon circle, count, ›.
  /// 48dp tall: a full tap area.
  Widget _buildCreditRow({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(HkRadius.chip),
      child: SizedBox(
        height: HkSize.minTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: ColorPalette.yellow50,
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 14, color: ColorPalette.appBarEnd),
            ),
            const SizedBox(width: 8),
            Text(label, style: HkText.body.copyWith(fontSize: 16)),
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: ColorPalette.gray500,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocalizedSwitchShopButton() {
    return Container(
      height: HkSize.button,
      decoration: BoxDecoration(
        gradient: ColorPalette.appBarGradient,
        borderRadius: BorderRadius.circular(HkRadius.button),
        boxShadow: ColorPalette.cardShadow,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: _openShopSwitcher,
          borderRadius: BorderRadius.circular(HkRadius.button),
          child: Center(
            child: Text(
              _strings.switchShop,
              style: HkText.button.copyWith(
                fontSize: 16,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openBillingSupport() async {
    final raw = _entitlement?.supportContact?.trim();
    if (raw == null || raw.isEmpty) return;

    Uri uri;
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      uri = Uri.parse(raw);
    } else if (raw.startsWith('+') || RegExp(r'^\d+$').hasMatch(raw)) {
      uri = Uri.parse('tel:$raw');
    } else if (raw.contains('@')) {
      uri = Uri.parse('mailto:$raw');
    } else {
      // WhatsApp contact: app -> wa.me in browser -> phone call.
      if (!mounted) return;
      await SupportLauncher.openSupportChat(context, number: raw);
      return;
    }

    var launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: ColorPalette.mandy,
          content: Text('সাপোর্টে যোগাযোগ করা যায়নি: $raw'),
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _entitlement = _billingAccessService.entitlement;
    _billingAccessService.entitlementNotifier
        .addListener(_handleEntitlementChange);
    _loadProfile();
    _loadCredits();
  }

  Future<void> _loadCredits() async {
    try {
      final balance = await SmsMarketingService().getBalance();
      if (!mounted) return;
      setState(() => _smsBalance = balance);
    } catch (_) {
      // Offline or not allowed: keep the credit rows hidden.
    }
  }

  Future<void> _openMarketing() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MarketingScreen()),
    );
    if (mounted) await _loadCredits();
  }

  @override
  void dispose() {
    _billingAccessService.entitlementNotifier
        .removeListener(_handleEntitlementChange);
    super.dispose();
  }

  void _handleEntitlementChange() {
    if (!mounted) return;
    setState(() {
      _entitlement = _billingAccessService.entitlement;
    });
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await _userService.getCurrentUserProfile();
      String? shopName = BusinessProfileService.instance.activeShopName;
      try {
        shopName =
            await BusinessProfileService.instance.fetchActiveShopName() ??
                shopName;
      } catch (_) {
        // Offline: keep the cached shop name.
      }
      if (!mounted) return;
      setState(() {
        _currentUser = profile;
        _shopName = shopName;
        _isProfileLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isProfileLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: ColorPalette.mandy,
          content: Text(
            'প্রোফাইল তথ্য লোড করা যায়নি।',
            style: _bodyStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }
  }

  String get _displayName {
    return profileDisplayName(
          ownerName: _currentUser?.name,
          shopName: _shopName,
        ) ??
        _strings.addName;
  }

  String get _displayRole {
    final role = _currentUser?.role.trim().toUpperCase();
    if (role == 'OWNER') return 'OWNER';
    if (role == 'STAFF') return 'STAFF';
    return 'USER';
  }

  String get _displayPhone {
    return profileDisplayPhone(
          phone: _currentUser?.phone,
          email: _currentUser?.email,
        ) ??
        _strings.phoneNotAdded;
  }

  String get _avatarText {
    final name = profileDisplayName(
      ownerName: _currentUser?.name,
      shopName: _shopName,
    );
    if (name == null) {
      return 'হ';
    }
    return name.characters.first.toUpperCase();
  }

  String? get _avatarUrl {
    final avatarUrl = _currentUser?.avatarUrl?.trim();
    if (avatarUrl == null || avatarUrl.isEmpty) {
      return null;
    }
    return avatarUrl;
  }

  double get _profileCompletion {
    final profile = _currentUser;
    if (profile == null) return 0;

    final completedFields = <bool>[
      profile.name.trim().isNotEmpty,
      profile.phone?.trim().isNotEmpty ?? false,
      profile.address?.trim().isNotEmpty ?? false,
      profile.email?.trim().isNotEmpty ?? false,
      profile.birthday != null,
      profile.gender?.trim().isNotEmpty ?? false,
      profile.avatarUrl?.trim().isNotEmpty ?? false,
    ].where((filled) => filled).length;

    return completedFields / 7;
  }

  void _showComingSoon(String label) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ColorPalette.nileBlue,
        content: Text(
          _strings.comingSoon(label),
          style: _bodyStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Future<void> _openProfileEdit() async {
    final profile = _currentUser;
    if (_isProfileLoading || profile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: ColorPalette.mandy,
          content: Text(
            'প্রোফাইল তথ্য এখনো প্রস্তুত নয়।',
            style: _bodyStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
      return;
    }

    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileEditScreen(initialProfile: profile),
      ),
    );

    if (updated == true && mounted) {
      await _loadProfile();
    }
  }

  Future<void> _openBusinessCard() async {
    // The card screen loads the profile itself; pass what we have so it
    // renders at once.
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BusinessCardScreen(initialProfile: _currentUser),
      ),
    );
    // The user may have edited the profile from the card screen.
    if (mounted) await _loadProfile();
  }

  Future<void> _openCashCounter() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (screenContext) => CashCounterScreen(
          onBack: () => Navigator.of(screenContext).pop(),
          onRefresh: () {
            ScaffoldMessenger.of(screenContext).showSnackBar(
              SnackBar(
                behavior: SnackBarBehavior.floating,
                content: Text(
                  'ক্যাশ কাউন্টার হিসাব লাইভ আপডেট হয়।',
                  style: _bodyStyle(fontWeight: FontWeight.w600),
                ),
              ),
            );
          },
          onHistory: () {
            ScaffoldMessenger.of(screenContext).showSnackBar(
              SnackBar(
                behavior: SnackBarBehavior.floating,
                content: Text(
                  'ক্যাশ কাউন্টার হিস্ট্রি পরে যোগ হবে।',
                  style: _bodyStyle(fontWeight: FontWeight.w600),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _openAppTraining() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AppTrainingScreen()),
    );
  }

  Future<void> _openSubscription() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
    );
    await _billingAccessService.refresh();
  }

  Future<void> _openShopSwitcher() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ShopSwitcherScreen()),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openHelpSupport() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const HelpSupportScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          appBar: HkAppBar(title: _strings.settingsTitle),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                  HkSpace.screenMargin, 12, HkSpace.screenMargin, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLocalizedProfileSection(),
                  const SizedBox(height: 16),
                  _buildLocalizedProfileStatusCard(),
                  const SizedBox(height: 12),
                  _buildLocalizedSubscriptionCard(),
                  const SizedBox(height: 16),
                  _buildLocalizedSwitchShopButton(),
                  const SizedBox(height: 20),
                  _buildSettingsGroup(
                    _strings.appSettingsSection,
                    _localizedAppSettings,
                  ),
                  const SizedBox(height: 20),
                  _buildSettingsGroup(
                    _strings.otherSection,
                    _localizedOtherSettings,
                  ),
                  if (kDebugMode) ...[
                    const SizedBox(height: 20),
                    _buildSettingsGroup('Debug', [
                      _SettingsAction(
                        label: 'Icon gallery (debug)',
                        icon: Icons.grid_view_rounded,
                        iconColor: ColorPalette.tealAccent,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const HkIconGalleryScreen(),
                          ),
                        ),
                      ),
                      _SettingsAction(
                        label: 'Reset popup state (debug)',
                        icon: Icons.restart_alt_rounded,
                        iconColor: ColorPalette.tealAccent,
                        onTap: () => _debugPopupAction(
                          PopupCoordinator.instance.resetForDebug,
                          'Popup state cleared. Restart the app.',
                        ),
                      ),
                      _SettingsAction(
                        label: 'Make rating sheet due (debug)',
                        icon: Icons.star_rate_rounded,
                        iconColor: ColorPalette.tealAccent,
                        onTap: () => _debugPopupAction(
                          PopupCoordinator
                              .instance.makeRatingEligibleForDebug,
                          'Install backdated 8 days, 10 sales. Restart the app.',
                        ),
                      ),
                    ]),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isLoggingOut ? null : _handleLocalizedLogout,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFF04438),
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: const Color(0xFFF04438),
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: Text(
                        _strings.logout,
                        style: _bodyStyle(
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_isLoggingOut)
          ColoredBox(
            color: Colors.black54,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _strings.loggingOut,
                    style: _bodyStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAvatarFallback() {
    return Text(
      _avatarText,
      style: HkText.title.copyWith(
        fontSize: 26,
        color: ColorPalette.gray700,
      ),
    );
  }

  Widget _buildSettingsGroup(String title, List<_SettingsAction> actions) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              title,
              style: HkText.body.copyWith(color: ColorPalette.gray500),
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
        const SizedBox(height: 12),
        for (final action in actions) _buildSettingsTile(action),
      ],
    );
  }

  /// 44dp row: white, radius 8, light shadow, 24dp icon. ⌄ rows expand in
  /// place, → rows open a screen, value rows show their value.
  Widget _buildSettingsTile(_SettingsAction action) {
    final isOpen = _expanded.contains(action.label);
    final VoidCallback? onTap = action.kind == _RowKind.expand
        ? () => setState(() {
              if (!_expanded.remove(action.label)) {
                _expanded.add(action.label);
              }
            })
        : action.onTap;

    final Widget trailing = switch (action.kind) {
      _RowKind.value => Text(
          action.trailingText ?? '',
          style: HkText.body.copyWith(color: ColorPalette.gray500),
        ),
      _RowKind.expand => AnimatedRotation(
          turns: isOpen ? 0.5 : 0,
          duration: const Duration(milliseconds: 200),
          child: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 24,
            color: AppTheme.textPrimary,
          ),
        ),
      _RowKind.screen => const Icon(
          Icons.arrow_forward_rounded,
          size: 24,
          color: AppTheme.textPrimary,
        ),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: HkSpace.gap),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ColorPalette.surface,
          borderRadius: BorderRadius.circular(HkRadius.card),
          boxShadow: ColorPalette.cardShadow,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(HkRadius.card),
                // 48dp (the reference draws 44dp): a full tap area.
                child: SizedBox(
                  height: HkSize.minTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Icon(action.icon, size: 24, color: action.iconColor),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            action.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: HkText.body.copyWith(fontSize: 16),
                          ),
                        ),
                        const SizedBox(width: 8),
                        trailing,
                      ],
                    ),
                  ),
                ),
              ),
              if (action.expanded != null)
                AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  alignment: Alignment.topCenter,
                  child: isOpen
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                          child: Column(
                            children: [
                              const Divider(
                                height: 1,
                                color: ColorPalette.gray200,
                              ),
                              const SizedBox(height: 8),
                              action.expanded!,
                            ],
                          ),
                        )
                      : const SizedBox(width: double.infinity),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// How a settings row behaves, which sets its trailing mark.
enum _RowKind {
  /// Opens a screen: →.
  screen,

  /// Expands in place: ⌄.
  expand,

  /// Shows a value at the right.
  value,
}

class _SettingsAction {
  final String label;
  final IconData icon;
  final Color iconColor;
  final VoidCallback? onTap;
  final _RowKind kind;
  final String? trailingText;

  /// Content shown under the row when a [_RowKind.expand] row is open.
  final Widget? expanded;

  const _SettingsAction({
    required this.label,
    required this.icon,
    required this.iconColor,
    this.onTap,
    this.kind = _RowKind.screen,
    this.trailingText,
    this.expanded,
  });
}

TextStyle _headingStyle({
  required double fontSize,
  required FontWeight fontWeight,
  required Color color,
}) {
  return GoogleFonts.notoSansBengali(
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    height: 1.1,
  );
}

TextStyle _bodyStyle({
  double fontSize = 14,
  FontWeight fontWeight = FontWeight.w500,
  Color color = ColorPalette.gray700,
  double? letterSpacing,
}) {
  return GoogleFonts.notoSansBengali(
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    letterSpacing: letterSpacing,
    height: 1.2,
  );
}
