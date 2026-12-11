import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/subscription_purchase.dart';
import 'package:wavezly/services/subscription_purchase_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/utils/support_launcher.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/widgets/subscription/eps_checkout_sheet.dart';
import 'package:wavezly/widgets/subscription/payment_method_tile.dart';
import 'package:wavezly/widgets/subscription/payment_request_sheet.dart';

/// What the payment screen sells: a subscription plan or an SMS pack.
class PurchasableItem {
  const PurchasableItem({
    required this.id,
    required this.titleBn,
    required this.priceBdt,
    this.descriptionBn,
  });

  final String id;
  final String titleBn;
  final num priceBdt;
  final String? descriptionBn;
}

/// Sends the payment request for the chosen channel and transaction id.
typedef PaymentRequestSubmitter = Future<void> Function(
  SubscriptionPaymentChannel channel,
  String transactionId,
);

/// "পেমেন্ট": the item being bought, an EPS online-payment tile (plans
/// only, when an active `eps` channel exists), one tile per mobile-banking
/// channel (tap: Send Money + transaction id sheet) and a WhatsApp tile for
/// manual payment. Pops with `true` once a request is submitted.
class SubscriptionPaymentScreen extends StatefulWidget {
  /// Pays for a subscription plan through [gateway].
  SubscriptionPaymentScreen({
    super.key,
    required SubscriptionPlan plan,
    required this.channels,
    required SubscriptionPurchaseGateway gateway,
    this.openUrl,
  })  : item = PurchasableItem(
          id: plan.id,
          titleBn: plan.titleBn,
          priceBdt: plan.priceBdt,
          descriptionBn: plan.descriptionBn,
        ),
        onSubmit = ((channel, transactionId) => gateway.submitRequest(
              plan: plan,
              channel: channel,
              transactionId: transactionId,
            )),
        footnote = null,
        epsGateway = gateway is EpsCheckoutGateway
            ? gateway as EpsCheckoutGateway
            : null,
        epsPlan = plan;

  /// Pays for any other item, such as an SMS pack.
  const SubscriptionPaymentScreen.generic({
    super.key,
    required this.item,
    required this.channels,
    required this.onSubmit,
    required this.footnote,
  })  : epsGateway = null,
        epsPlan = null,
        openUrl = null;

  final PurchasableItem item;
  final List<SubscriptionPaymentChannel> channels;
  final PaymentRequestSubmitter onSubmit;

  /// Shown under the transaction id field: what happens after approval
  /// (null: the subscription default).
  final String? footnote;

  /// Online EPS checkout, for subscription plans only (null: hidden).
  final EpsCheckoutGateway? epsGateway;
  final SubscriptionPlan? epsPlan;

  /// Opens the EPS page (null: the browser). For tests.
  final Future<bool> Function(Uri url)? openUrl;

  @override
  State<SubscriptionPaymentScreen> createState() =>
      _SubscriptionPaymentScreenState();
}

class _SubscriptionPaymentScreenState extends State<SubscriptionPaymentScreen> {
  bool _startingEps = false;

  Future<void> _openChannel(SubscriptionPaymentChannel channel) async {
    final s = AppStrings.maybeOf(context);
    final sent = await PaymentRequestSheet.show(
      context,
      channel: channel,
      amountBdt: widget.item.priceBdt,
      footnote: widget.footnote ?? s.subPayFootnote,
      onSubmit: (trxId) => widget.onSubmit(channel, trxId),
    );
    if (sent != true || !mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ColorPalette.success,
        content: Text(
          s.subPaySent,
          style: GoogleFonts.notoSansBengali(color: ColorPalette.surface),
        ),
      ),
    );
    Navigator.pop(context, true);
  }

  Future<void> _startEps() async {
    final gateway = widget.epsGateway;
    final plan = widget.epsPlan;
    if (gateway == null || plan == null || _startingEps) return;
    final s = AppStrings.maybeOf(context);
    setState(() => _startingEps = true);
    EpsCheckoutStart start;
    try {
      start = await gateway.startEpsCheckout(plan);
    } catch (_) {
      if (mounted) {
        setState(() => _startingEps = false);
        _toast(s.subEpsStartFailed, ColorPalette.danger);
      }
      return;
    }
    if (!mounted) return;
    setState(() => _startingEps = false);
    final status = await EpsCheckoutSheet.show(
      context,
      gateway: gateway,
      start: start,
      openUrl: widget.openUrl,
    );
    if (!mounted) return;
    if (status == 'approved') {
      _toast(s.subEpsApproved, ColorPalette.success);
      Navigator.pop(context, true);
    } else if (status == 'rejected') {
      _toast(s.subEpsRejected, ColorPalette.danger);
    }
  }

  void _toast(String text, Color color) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: color,
        content: Text(
          text,
          style: GoogleFonts.notoSansBengali(color: ColorPalette.surface),
        ),
      ),
    );
  }

  void _openWhatsApp() {
    final s = AppStrings.maybeOf(context);
    SupportLauncher.openSupportChat(
      context,
      text: s.subPayWhatsAppText(
        widget.item.titleBn,
        formatTaka(widget.item.priceBdt),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.maybeOf(context);
    final scaler = MediaQuery.textScalerOf(context);
    final tileHeight = HkSize.grow(scaler, 110, 22);
    final mobileChannels =
        widget.channels.where((c) => c.method != 'eps').toList();
    final epsChannel = widget.epsGateway == null || widget.epsPlan == null
        ? null
        : widget.channels.where((c) => c.method == 'eps').firstOrNull;
    return Scaffold(
      backgroundColor: ColorPalette.surface,
      appBar: HkAppBar(title: s.subPayTitle),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text(s.subPayFor, style: _style(color: ColorPalette.gray600)),
          const SizedBox(height: 6),
          _SelectedItemCard(item: widget.item),
          if (epsChannel != null) ...[
            const SizedBox(height: 24),
            Text(s.subEpsTitle, style: _style(fontSize: 20)),
            const SizedBox(height: 4),
            Text(s.subEpsNote, style: _style(color: ColorPalette.gray700)),
            const SizedBox(height: 12),
            _TileGrid(
              height: tileHeight,
              children: [
                Stack(
                  fit: StackFit.expand,
                  children: [
                    PaymentMethodTile.channel(
                      channel: epsChannel,
                      onTap: _startEps,
                    ),
                    if (_startingEps)
                      const Center(child: CircularProgressIndicator()),
                  ],
                ),
              ],
            ),
          ],
          if (mobileChannels.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(s.subPayMobileTitle, style: _style(fontSize: 20)),
            const SizedBox(height: 4),
            Text(
              s.subPayMobileNote,
              style: _style(color: ColorPalette.gray700),
            ),
            const SizedBox(height: 12),
            _TileGrid(
              height: tileHeight,
              children: [
                for (final channel in mobileChannels)
                  PaymentMethodTile.channel(
                    channel: channel,
                    onTap: () => _openChannel(channel),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 24),
          Text(s.subPayManualTitle, style: _style(fontSize: 20)),
          const SizedBox(height: 4),
          Text(
            s.subPayManualNote,
            style: _style(color: ColorPalette.gray700),
          ),
          const SizedBox(height: 12),
          _TileGrid(
            height: tileHeight,
            children: [
              PaymentMethodTile.whatsApp(
                label: s.subPayWhatsApp,
                onTap: _openWhatsApp,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Two tiles per row, 16dp apart.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.height, required this.children});

  final double height;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += 2) {
      if (i > 0) rows.add(const SizedBox(height: 16));
      rows.add(
        SizedBox(
          height: height,
          child: Row(
            children: [
              Expanded(child: children[i]),
              const SizedBox(width: 16),
              Expanded(
                child: i + 1 < children.length
                    ? children[i + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}

class _SelectedItemCard extends StatelessWidget {
  const _SelectedItemCard({required this.item});

  final PurchasableItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: ColorPalette.blue50,
        borderRadius: BorderRadius.circular(HkRadius.card),
        border: Border.all(color: ColorPalette.primary),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.titleBn,
                  style: _style(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                if ((item.descriptionBn ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(item.descriptionBn!, style: _style(fontSize: 14)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatTaka(item.priceBdt),
            style: _style(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

TextStyle _style({
  double fontSize = 14,
  FontWeight fontWeight = FontWeight.w400,
  Color color = ColorPalette.gray800,
}) {
  return GoogleFonts.notoSansBengali(
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
  );
}
