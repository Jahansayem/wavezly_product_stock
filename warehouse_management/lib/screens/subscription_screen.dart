import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/models/subscription_purchase.dart';
import 'package:wavezly/screens/subscription_payment_screen.dart';
import 'package:wavezly/services/billing_access_service.dart';
import 'package:wavezly/services/subscription_purchase_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/subscription/benefit_carousel.dart';
import 'package:wavezly/widgets/subscription/plan_card.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen(
      {super.key, this.gateway, this.autoPlayBanner = true});

  final SubscriptionPurchaseGateway? gateway;

  /// Turns the benefit banner on its own (off in some tests).
  final bool autoPlayBanner;

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  late final SubscriptionPurchaseGateway _gateway;
  SubscriptionCatalog? _catalog;
  SubscriptionPlan? _selectedPlan;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _gateway = widget.gateway ?? SubscriptionPurchaseService();
    _loadCatalog();
  }

  Future<void> _loadCatalog() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final catalog = await _gateway.loadCatalog();
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        // Nothing is preselected: the button turns on after a tap.
        if (!catalog.plans.any((plan) => plan.id == _selectedPlan?.id)) {
          _selectedPlan = null;
        }
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = AppStrings.maybeOf(context).subLoadError;
      });
    }
  }

  Future<void> _openPayment() async {
    final plan = _selectedPlan;
    final channels = _catalog?.channels ?? const [];
    if (plan == null || channels.isEmpty || _catalog?.pendingRequest != null) {
      return;
    }
    final submitted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SubscriptionPaymentScreen(
          plan: plan,
          channels: channels,
          gateway: _gateway,
        ),
      ),
    );
    if (submitted == true) {
      await _loadCatalog();
      await BillingAccessService.instance.refresh();
    }
  }

  bool get _canPurchase {
    final catalog = _catalog;
    return !_isLoading &&
        _selectedPlan != null &&
        catalog != null &&
        catalog.plans.isNotEmpty &&
        catalog.channels.isNotEmpty &&
        catalog.pendingRequest == null;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.maybeOf(context);
    final catalog = _catalog;
    final pending = catalog?.pendingRequest;
    return Scaffold(
      backgroundColor: ColorPalette.surface,
      appBar: HkAppBar(title: s.subscription),
      body: RefreshIndicator(
        onRefresh: _loadCatalog,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              HkSpace.screenMargin, 8, HkSpace.screenMargin, 16),
          children: [
            const _Greeting(),
            const SizedBox(height: 16),
            SubscriptionBenefitCarousel(autoPlay: widget.autoPlayBanner),
            const SizedBox(height: 13),
            Center(
              child: Text(
                s.subPackagesTitle,
                style: _style(fontSize: 18, fontWeight: FontWeight.w400)
                    .copyWith(decoration: TextDecoration.underline),
              ),
            ),
            const SizedBox(height: 13),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 42),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_errorMessage != null)
              _EmptyState(message: _errorMessage!, onRefresh: _loadCatalog)
            else if ((catalog?.plans ?? const []).isEmpty)
              _EmptyState(message: s.subNoPlans, onRefresh: _loadCatalog)
            else ...[
              if (pending != null) ...[
                _PendingRequestCard(request: pending),
                const SizedBox(height: 16),
              ],
              for (final plan in catalog!.plans) ...[
                SubscriptionPlanCard(
                  plan: plan,
                  selected: _selectedPlan?.id == plan.id,
                  onTap: pending == null
                      ? () => setState(() => _selectedPlan = plan)
                      : null,
                ),
                const SizedBox(height: 16),
              ],
              if (catalog.channels.isEmpty)
                Text(
                  s.subNoChannels,
                  style: _style(color: ColorPalette.danger),
                  textAlign: TextAlign.center,
                ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              HkSpace.screenMargin, 8, HkSpace.screenMargin, 8),
          child: SubscriptionInvestButton(
            label: pending != null ? s.subPendingButton : s.subInvest,
            onPressed: _canPurchase ? _openPayment : null,
          ),
        ),
      ),
    );
  }
}

/// The bottom button: primary blue, 48dp, label centred and a chevron at the
/// right edge; gray until a plan is chosen.
class SubscriptionInvestButton extends StatelessWidget {
  const SubscriptionInvestButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return SizedBox(
      height: HkSize.button,
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: ColorPalette.primary,
          disabledBackgroundColor: ColorPalette.gray200,
          foregroundColor: ColorPalette.surface,
          disabledForegroundColor: ColorPalette.gray400,
          elevation: enabled ? 2 : 0,
          shadowColor: ColorPalette.primary.withValues(alpha: 0.4),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(HkRadius.button),
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: _style(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color:
                        enabled ? ColorPalette.surface : ColorPalette.gray400,
                  ),
                ),
              ),
            ),
            const Align(
              alignment: Alignment.centerRight,
              child: Icon(Icons.chevron_right_rounded, size: 24),
            ),
          ],
        ),
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting();

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.maybeOf(context);
    return Column(
      children: [
        const SizedBox(
          height: 40,
          child: Center(
            child: Text('👏', style: TextStyle(fontSize: 30)),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          s.subGreetingTitle,
          style: _style(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          s.subGreetingBody,
          style: _style(fontSize: 16, fontWeight: FontWeight.w400),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _PendingRequestCard extends StatelessWidget {
  const _PendingRequestCard({required this.request});

  final SubscriptionPaymentRequest request;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.maybeOf(context);
    return Container(
      padding: const EdgeInsets.all(HkSpace.cardPadding),
      decoration: BoxDecoration(
        color: ColorPalette.yellow50,
        border: Border.all(color: ColorPalette.warningAmber),
        borderRadius: BorderRadius.circular(HkRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.subPendingTitle,
            style: _style(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            s.subPendingDetail(request.planTitleBn, request.transactionId),
            style: _style(fontSize: 13, color: ColorPalette.gray700),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message, required this.onRefresh});

  final String message;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Text(message, style: _style(), textAlign: TextAlign.center),
          const SizedBox(height: 12),
          TextButton(
            onPressed: onRefresh,
            style: TextButton.styleFrom(
              minimumSize: const Size(HkSize.minTap, HkSize.minTap),
            ),
            child: Text(AppStrings.maybeOf(context).subRetry),
          ),
        ],
      ),
    );
  }
}

TextStyle _style({
  double fontSize = 14,
  FontWeight fontWeight = FontWeight.w500,
  Color color = ColorPalette.gray800,
}) {
  return GoogleFonts.notoSansBengali(
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
  );
}
