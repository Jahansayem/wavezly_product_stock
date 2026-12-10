import 'package:flutter/material.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/models/subscription_purchase.dart';
import 'package:wavezly/screens/help_support_screen.dart';
import 'package:wavezly/screens/subscription_payment_screen.dart';
import 'package:wavezly/services/billing_access_service.dart';
import 'package:wavezly/services/subscription_purchase_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key, this.gateway});

  final SubscriptionPurchaseGateway? gateway;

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
        _selectedPlan = catalog.plans.isEmpty
            ? null
            : catalog.plans.firstWhere(
                (plan) => plan.isFeatured,
                orElse: () => catalog.plans.first,
              );
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'সাবস্ক্রিপশন তথ্য লোড করা যাচ্ছে না।';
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
        catalog != null &&
        catalog.plans.isNotEmpty &&
        catalog.channels.isNotEmpty &&
        catalog.pendingRequest == null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorPalette.canvas,
      appBar: AppBar(
        backgroundColor: ColorPalette.appBarStart,
        surfaceTintColor: Colors.transparent,
        elevation: 1,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'সাবস্ক্রিপশন',
          style: _style(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Colors.black,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const HelpSupportScreen()),
            ),
            icon: const Icon(Icons.help_outline_rounded, color: Colors.black),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadCatalog,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
          children: [
            const _Greeting(),
            const SizedBox(height: 20),
            const _TestimonialBanner(),
            const SizedBox(height: 22),
            Center(
              child: Text(
                'আমাদের প্যাকেজসমূহ',
                style: _style(fontSize: 19, fontWeight: FontWeight.w700),
              ),
            ),
            const Divider(color: ColorPalette.gray800, thickness: 2),
            const SizedBox(height: 10),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 42),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_errorMessage != null)
              _EmptyState(message: _errorMessage!, onRefresh: _loadCatalog)
            else if ((_catalog?.plans ?? const []).isEmpty)
              _EmptyState(
                message: 'এই মুহূর্তে কোনো প্যাকেজ পাওয়া যাচ্ছে না।',
                onRefresh: _loadCatalog,
              )
            else ...[
              if (_catalog?.pendingRequest != null)
                _PendingRequestCard(request: _catalog!.pendingRequest!),
              for (final plan in _catalog!.plans) ...[
                const SizedBox(height: 12),
                _PlanCard(
                  plan: plan,
                  selected: _selectedPlan?.id == plan.id,
                  onTap: _catalog!.pendingRequest == null
                      ? () => setState(() => _selectedPlan = plan)
                      : null,
                ),
              ],
              if (_catalog!.channels.isEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'পেমেন্ট নম্বর এখনো কনফিগার করা হয়নি। সহায়তার জন্য যোগাযোগ করুন।',
                  style: _style(color: ColorPalette.red600),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: ElevatedButton(
            onPressed: _canPurchase ? _openPayment : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: ColorPalette.appBarStart,
              disabledBackgroundColor: ColorPalette.gray200,
              foregroundColor: Colors.black,
              disabledForegroundColor: ColorPalette.gray400,
              minimumSize: const Size(double.infinity, 54),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _catalog?.pendingRequest != null
                      ? 'রিকোয়েস্ট যাচাই চলছে'
                      : 'সাবস্ক্রিপশনে বিনিয়োগ করুন',
                  style: _style(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _canPurchase ? Colors.black : ColorPalette.gray400,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.arrow_forward_ios_rounded, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Text('👏', style: TextStyle(fontSize: 38)),
        Text(
          'অভিনন্দন!',
          style: _style(fontSize: 25, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          'আপনি আপনার ব্যবসা ও জীবন উন্নত করার সঠিক সিদ্ধান্ত নিচ্ছেন।',
          style: _style(fontSize: 16, color: ColorPalette.gray700),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _TestimonialBanner extends StatelessWidget {
  const _TestimonialBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 162,
      decoration: BoxDecoration(
        color: const Color(0xFFFFD233),
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 16, 4, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings.of(context).support24Hours,
                          style: _style(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.black,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '- এম ডি রবিউল, শ্রীপুর, গাজীপুর',
                          style: _style(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Container(
                    height: double.infinity,
                    color: const Color(0xFFF1C532),
                    alignment: Alignment.bottomCenter,
                    child: const Icon(
                      Icons.person_rounded,
                      size: 92,
                      color: Color(0xFF363636),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Positioned(
            bottom: 8,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _Dot(),
                _Dot(active: true),
                _Dot(),
                _Dot(),
                _Dot(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({this.active = false});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 7,
      height: 7,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: active ? Colors.white : Colors.white54,
        shape: BoxShape.circle,
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.selected,
    required this.onTap,
  });

  final SubscriptionPlan plan;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? ColorPalette.appBarStart : ColorPalette.gray200,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          plan.titleBn,
                          style:
                              _style(fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                      ),
                      if ((plan.badgeBn ?? '').isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: ColorPalette.green600,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            plan.badgeBn!,
                            style: _style(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    plan.descriptionBn,
                    style: _style(color: ColorPalette.gray600),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (plan.originalPriceBdt != null)
                  Text(
                    formatTaka(plan.originalPriceBdt!),
                    style: _style(
                      fontSize: 13,
                      color: ColorPalette.red500,
                    ).copyWith(decoration: TextDecoration.lineThrough),
                  ),
                Text(
                  formatTaka(plan.priceBdt),
                  style: _style(fontSize: 20, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingRequestCard extends StatelessWidget {
  const _PendingRequestCard({required this.request});

  final SubscriptionPaymentRequest request;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ColorPalette.yellow50,
        border: Border.all(color: ColorPalette.appBarStart),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'আপনার পেমেন্ট রিকোয়েস্ট যাচাই চলছে',
            style: _style(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            '${request.planTitleBn} - ট্রানজেকশন আইডি: ${request.transactionId}',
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
            child: const Text('আবার চেষ্টা করুন'),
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
  return GoogleFonts.hindSiliguri(
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
  );
}
