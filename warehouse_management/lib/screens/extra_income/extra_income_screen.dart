import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/partner_service.dart';
import 'package:wavezly/services/app_lock_service.dart';
import 'package:wavezly/services/partner_services_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/support_launcher.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/widgets/hk/hk_icon.dart';

/// বাড়তি আয় tab (report §3.13).
///
/// From top to bottom: a hero banner, the partner services as 2-column
/// bordered cards, and the yellow "পরামর্শ নিন" banner. There is no source of
/// real success stories, so that section is not shown (report §5, bug 7).
/// The services come from the Supabase `partner_services` table, so partners
/// are added without an app release. A card with a url opens it in the in-app
/// browser, and a card without one shows "শীঘ্রই আসছে".
class ExtraIncomeScreen extends StatefulWidget {
  const ExtraIncomeScreen({super.key, this.service});

  /// Injected in tests; defaults to the Supabase-backed service.
  final PartnerServicesService? service;

  /// Optional hero art; the placeholder is drawn until it is bundled.
  static const String heroAsset = 'assets/banners/extra_income.png';

  // Drawn sizes measured on the reference (dp).
  static const double heroHeight = 175;
  static const double heroToCardsGap = 40;
  static const double serviceCardHeight = 156;
  static const double serviceBorderWidth = 1.5;
  static const double illustrationSize = 64;

  @override
  State<ExtraIncomeScreen> createState() => _ExtraIncomeScreenState();
}

class _ExtraIncomeScreenState extends State<ExtraIncomeScreen> {
  late final PartnerServicesService _service =
      widget.service ?? PartnerServicesService();

  List<PartnerService>? _services;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cached = await _service.loadCached();
    if (mounted && cached != null && _services == null) {
      setState(() => _services = cached);
    }
    await _refresh();
  }

  Future<void> _refresh() async {
    final fresh = await _service.fetch();
    if (mounted) setState(() => _services = fresh);
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: ColorPalette.gray800,
          content: Text(
            message,
            style: HkText.body.copyWith(color: ColorPalette.surface),
          ),
        ),
      );
  }

  Future<void> _openService(PartnerService service) async {
    if (service.isComingSoon) {
      _snack(AppStrings.maybeOf(context).shopComingSoon);
      return;
    }
    final uri = Uri.tryParse(service.url!.trim());
    final failed = AppStrings.maybeOf(context).extraLinkFailed;
    if (uri == null || !uri.hasScheme) {
      _snack(failed);
      return;
    }
    final opened = await AppLockService.instance.runWithoutLock(() async {
      for (final mode in [
        LaunchMode.inAppBrowserView,
        LaunchMode.externalApplication,
      ]) {
        try {
          if (await launchUrl(uri, mode: mode)) return true;
        } catch (_) {
          // Try the next mode.
        }
      }
      return false;
    });
    if (!opened && mounted) _snack(failed);
  }

  void _showContactSheet() {
    final s = AppStrings.maybeOf(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: ColorPalette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ColorPalette.gray300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                s.extraContactSheetTitle,
                style: HkText.title.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              _ContactOption(
                icon: Icons.chat_outlined,
                color: const Color(0xFF25D366),
                title: s.extraWhatsapp,
                subtitle: s.extraWhatsappHint,
                onTap: () {
                  Navigator.pop(sheetContext);
                  SupportLauncher.openSupportChat(context);
                },
              ),
              const SizedBox(height: 8),
              _ContactOption(
                icon: Icons.call_outlined,
                color: ColorPalette.blue600,
                title: s.extraCall,
                subtitle: SupportLauncher.supportCallNumber,
                onTap: () {
                  Navigator.pop(sheetContext);
                  SupportLauncher.callSupport(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.maybeOf(context);
    final services = _services;
    return Scaffold(
      // The shared tab header comes from MainNavigation.
      backgroundColor: ColorPalette.canvas,
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            HkSpace.screenMargin,
            HkSpace.screenMargin,
            HkSpace.screenMargin,
            24,
          ),
          children: [
            HkBannerSlot(
              height: ExtraIncomeScreen.heroHeight,
              asset: ExtraIncomeScreen.heroAsset,
              semanticLabel: s.extraHeroTitle,
              onTap: _showContactSheet,
              placeholder: _HeroPlaceholder(
                title: s.extraHeroTitle,
                body: s.extraHeroBody,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                _sectionInset,
                ExtraIncomeScreen.heroToCardsGap,
                _sectionInset,
                _cardGap,
              ),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: services?.length ?? 4,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: _cardGap,
                  crossAxisSpacing: _cardGap,
                  // Grows with the system font (room for a 3rd title line)
                  // so the title is never cut.
                  mainAxisExtent: HkSize.grow(
                    MediaQuery.textScalerOf(context),
                    ExtraIncomeScreen.serviceCardHeight,
                    80,
                  ),
                ),
                itemBuilder: (_, i) => services == null
                    ? const _ServiceCardSkeleton()
                    : _ServiceCard(
                        service: services[i],
                        onTap: () => _openService(services[i]),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: _sectionInset),
              child: _ConsultBanner(
                title: s.extraConsultTitle,
                body: s.extraConsultBody,
                buttonLabel: s.extraContact,
                onContact: _showContactSheet,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Side and gap of the service grid and the consult banner, inside the
/// screen margin (16dp from the screen edge, as measured).
const double _sectionInset = HkSpace.screenMargin;

/// Gap between service cards, and above the consult banner (measured 17dp).
const double _cardGap = HkSpace.screenMargin * 2;

/// Partner icon keys that have an illustrated Halkhata icon.
const Map<String, HkIcons> _illustrationsByKey = {
  'local_shipping': HkIcons.serviceImport,
  'storefront': HkIcons.serviceDropship,
  'bolt': HkIcons.serviceRecharge,
  'medical_services': HkIcons.serviceDoctor,
};

const Map<String, IconData> _iconsByKey = {
  'local_shipping': Icons.local_shipping_outlined,
  'storefront': Icons.storefront_outlined,
  'bolt': Icons.bolt,
  'medical_services': Icons.medical_services_outlined,
  'payments': Icons.payments_outlined,
  'phone_android': Icons.phone_android,
  'school': Icons.school_outlined,
  'local_hospital': Icons.local_hospital_outlined,
  'shopping_cart': Icons.shopping_cart_outlined,
  'shopping_bag': Icons.shopping_bag_outlined,
  'account_balance': Icons.account_balance_outlined,
  'account_balance_wallet': Icons.account_balance_wallet_outlined,
  'credit_card': Icons.credit_card,
  'savings': Icons.savings_outlined,
  'receipt': Icons.receipt_long_outlined,
  'local_offer': Icons.local_offer_outlined,
  'inventory': Icons.inventory_2_outlined,
  'flight': Icons.flight_outlined,
  'health': Icons.health_and_safety_outlined,
  'insurance': Icons.verified_user_outlined,
  'support_agent': Icons.support_agent,
};

IconData partnerServiceIcon(String key) => _iconsByKey[key] ?? Icons.apps;

// ---------------------------------------------------------------------------
// Sections

/// Amber hero with Halkhata's own copy, shown until hero art exists.
class _HeroPlaceholder extends StatelessWidget {
  const _HeroPlaceholder({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: ColorPalette.appBarGradient),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: HkText.title.copyWith(height: 1.3),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    body,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: HkText.body.copyWith(
                      fontSize: 13,
                      height: 1.4,
                      color: ColorPalette.gray800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            const HkIcon(
              HkIcons.navExtraIncomeFilled,
              size: 72,
              color: ColorPalette.gray900,
            ),
          ],
        ),
      ),
    );
  }
}

/// White card with a 1.5dp amber border: a 64dp illustration over a
/// centred label of at most 2 lines.
class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.service, required this.onTap});

  final PartnerService service;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(HkRadius.card);
    final illustration = _illustrationsByKey[service.icon];
    return Semantics(
      button: true,
      label: service.title,
      excludeSemantics: true,
      child: Material(
        color: ColorPalette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(
            color: ColorPalette.appBarEnd,
            width: ExtraIncomeScreen.serviceBorderWidth,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox.square(
                  dimension: ExtraIncomeScreen.illustrationSize,
                  child: Center(
                    child: illustration != null
                        ? HkIcon(
                            illustration,
                            size: ExtraIncomeScreen.illustrationSize,
                          )
                        : Icon(
                            partnerServiceIcon(service.icon),
                            size: 40,
                            color: HkIcon.primaryColor,
                          ),
                  ),
                ),
                // 8dp: a 3-line title (360dp-wide phones) still fits 156dp.
                const SizedBox(height: 8),
                Text(
                  service.title,
                  // 3 lines so long titles fit at a large system font.
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: HkText.body.copyWith(height: 1.4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ServiceCardSkeleton extends StatelessWidget {
  const _ServiceCardSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget block(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: ColorPalette.gray100,
            borderRadius: BorderRadius.circular(4),
          ),
        );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ColorPalette.surface,
        borderRadius: BorderRadius.circular(HkRadius.card),
        border: Border.all(
          color: ColorPalette.gray200,
          width: ExtraIncomeScreen.serviceBorderWidth,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          block(
            ExtraIncomeScreen.illustrationSize,
            ExtraIncomeScreen.illustrationSize,
          ),
          const SizedBox(height: 12),
          block(100, 12),
          const SizedBox(height: 6),
          block(70, 12),
        ],
      ),
    );
  }
}

/// Flat yellow "পরামর্শ নিন" banner with a white contact button.
class _ConsultBanner extends StatelessWidget {
  const _ConsultBanner({
    required this.title,
    required this.body,
    required this.buttonLabel,
    required this.onContact,
  });

  final String title;
  final String body;
  final String buttonLabel;
  final VoidCallback onContact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ColorPalette.appBarStart,
        borderRadius: BorderRadius.circular(HkRadius.card),
      ),
      child: Row(
        children: [
          const HkIcon(
            HkIcons.consultExpert,
            size: 56,
            color: ColorPalette.gray900,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: HkText.title.copyWith(fontSize: 18, height: 1.3),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: HkText.body.copyWith(
                    height: 1.4,
                    color: ColorPalette.gray800,
                  ),
                ),
                const SizedBox(height: 4),
                // 37dp drawn inside a 48dp tap area.
                SizedBox(
                  height: HkSize.minTap,
                  child: TextButton(
                    onPressed: onContact,
                    style: TextButton.styleFrom(
                      backgroundColor: ColorPalette.surface,
                      foregroundColor: ColorPalette.gray900,
                      minimumSize: const Size(0, 37),
                      fixedSize: const Size.fromHeight(37),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      tapTargetSize: MaterialTapTargetSize.padded,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(HkRadius.button),
                      ),
                    ),
                    child: Text(buttonLabel, style: HkText.button),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactOption extends StatelessWidget {
  const _ContactOption({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ColorPalette.canvas,
      borderRadius: BorderRadius.circular(12),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(icon, color: color),
        ),
        title: Text(
          title,
          style: HkText.body.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: HkText.body.copyWith(
            fontSize: 12,
            color: ColorPalette.gray600,
          ),
        ),
        trailing: const Icon(Icons.chevron_right, color: ColorPalette.gray500),
      ),
    );
  }
}
