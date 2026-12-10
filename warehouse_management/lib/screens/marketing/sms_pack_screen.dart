import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/subscription_purchase.dart';
import 'package:wavezly/screens/subscription_payment_screen.dart';
import 'package:wavezly/services/sms_marketing_service.dart';
import 'package:wavezly/services/subscription_purchase_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';

const _appBarYellow = Color(0xFFFDC003);
const _primary = Color(0xFF2563EB);
const _onSurface = Color(0xFF191C1E);
const _onSurfaceVariant = Color(0xFF434655);

/// এসএমএস কিনুন: pick an SMS pack and pay for it through the same manual
/// payment flow as subscriptions. Credits are added when an admin approves
/// the request. Pops with `true` when a request was submitted.
class SmsPackScreen extends StatefulWidget {
  const SmsPackScreen({super.key, this.service, this.purchaseGateway});

  final SmsMarketingService? service;
  final SubscriptionPurchaseGateway? purchaseGateway;

  @override
  State<SmsPackScreen> createState() => _SmsPackScreenState();
}

class _SmsPackScreenState extends State<SmsPackScreen> {
  late final SmsMarketingService _service =
      widget.service ?? SmsMarketingService();
  late final SubscriptionPurchaseGateway _gateway =
      widget.purchaseGateway ?? SubscriptionPurchaseService();

  List<SmsPack> _packs = const [];
  List<SubscriptionPaymentChannel> _channels = const [];
  SmsPackRequest? _pending;
  SmsPack? _selected;
  bool _loading = true;
  bool _failed = false;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final results = await Future.wait<dynamic>([
        _service.getPacks(),
        _gateway.loadCatalog(),
        _service.pendingPackRequest(),
      ]);
      if (!mounted) return;
      setState(() {
        _packs = results[0] as List<SmsPack>;
        _channels = (results[1] as SubscriptionCatalog).channels;
        _pending = results[2] as SmsPackRequest?;
        _selected = _packs.isEmpty
            ? null
            : _packs.firstWhere(
                (p) => p.id == _selected?.id,
                orElse: () => _packs.first,
              );
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _buy() async {
    final pack = _selected;
    if (pack == null || _channels.isEmpty || _pending != null) return;
    final s = AppStrings.of(context);
    final submitted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SubscriptionPaymentScreen.generic(
          item: PurchasableItem(
            id: pack.id,
            titleBn: pack.titleBn,
            priceBdt: pack.priceBdt,
          ),
          channels: _channels,
          footnote: s.smsPackFootnote,
          onSubmit: (channel, transactionId) => _service.submitPackRequest(
            pack: pack,
            channelId: channel.id,
            transactionId: transactionId,
          ),
        ),
      ),
    );
    if (submitted == true) {
      _submitted = true;
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final canBuy = !_loading &&
        _selected != null &&
        _channels.isNotEmpty &&
        _pending == null;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _submitted);
      },
      child: Scaffold(
        backgroundColor: ColorPalette.gray50,
        appBar: AppBar(
          backgroundColor: _appBarYellow,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.black),
            onPressed: () => Navigator.pop(context, _submitted),
          ),
          title: Text(
            s.buySmsTitle,
            style: GoogleFonts.anekBangla(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Colors.black,
            ),
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _failed
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          s.smsHistoryLoadFailed,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.anekBangla(
                            color: _onSurfaceVariant,
                          ),
                        ),
                        TextButton(onPressed: _load, child: Text(s.tryAgain)),
                      ],
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (_pending != null) _PendingBanner(request: _pending!),
                      for (final pack in _packs)
                        _PackTile(
                          pack: pack,
                          selected: pack.id == _selected?.id,
                          onTap: _pending == null
                              ? () => setState(() => _selected = pack)
                              : null,
                        ),
                    ],
                  ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: FilledButton(
              onPressed: canBuy ? _buy : null,
              style: FilledButton.styleFrom(
                backgroundColor: _primary,
                minimumSize: const Size(double.infinity, 52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                _selected == null
                    ? s.buySms
                    : '${s.buySms} • ${NumberFormatter.formatCurrencyInt(_selected!.priceBdt.toDouble())}',
                style: GoogleFonts.anekBangla(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PendingBanner extends StatelessWidget {
  const _PendingBanner({required this.request});

  final SmsPackRequest request;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ColorPalette.yellow50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _appBarYellow),
      ),
      child: Row(
        children: [
          const Icon(Icons.hourglass_top_rounded, color: ColorPalette.amber600),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.pendingRequest,
                  style: GoogleFonts.anekBangla(
                    fontWeight: FontWeight.w700,
                    color: _onSurface,
                  ),
                ),
                Text(
                  '${request.packTitleBn} • ${NumberFormatter.formatCurrencyInt(request.amountBdt.toDouble())} • TrxID ${request.transactionId}',
                  style: GoogleFonts.anekBangla(
                    fontSize: 13,
                    color: _onSurfaceVariant,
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

class _PackTile extends StatelessWidget {
  const _PackTile({
    required this.pack,
    required this.selected,
    required this.onTap,
  });

  final SmsPack pack;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final perSms = pack.priceBdt / pack.smsCount;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? _primary : ColorPalette.slate200,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? _primary : ColorPalette.gray400,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pack.titleBn,
                      style: GoogleFonts.anekBangla(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _onSurface,
                      ),
                    ),
                    Text(
                      'প্রতি এসএমএস ৳${NumberFormatter.formatToBengali(perSms.toDouble(), decimals: 2)}',
                      style: GoogleFonts.anekBangla(
                        fontSize: 12,
                        color: _onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                NumberFormatter.formatCurrencyInt(pack.priceBdt.toDouble()),
                style: GoogleFonts.anekBangla(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
