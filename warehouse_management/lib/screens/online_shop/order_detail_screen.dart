import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:wavezly/functions/toast.dart';
import 'package:wavezly/models/online_order.dart';
import 'package:wavezly/screens/online_shop/order_widgets.dart';
import 'package:wavezly/services/online_order_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/widgets/gradient_app_bar.dart';

/// One storefront order: customer, items, payment, fraud check, a status
/// timeline and the next action (কনফার্ম / শিপ / ডেলিভারড / বাতিল).
class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key, required this.orderId, this.initial});

  final String orderId;

  /// Shown at once while the fresh copy loads.
  final OnlineOrder? initial;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  final OnlineOrderService _service = OnlineOrderService();
  OnlineOrder? _order;
  bool _loading = true;
  bool _busy = false;
  StreamSubscription<void>? _sub;

  @override
  void initState() {
    super.initState();
    _order = widget.initial;
    _load();
    _sub = _service.changes.listen((_) => _load());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final order = await _service.fetchOrder(widget.orderId);
      if (mounted) setState(() => _order = order ?? _order);
    } catch (e) {
      debugPrint('OrderDetailScreen load error: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _run(Future<OnlineOrder> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      final updated = await action();
      if (mounted) setState(() => _order = updated);
      showTextToast(done);
    } catch (e) {
      showTextToast(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm(OnlineOrder o) => _run(() => _service.confirmOrder(o),
      'অর্ডার কনফার্ম হয়েছে, বিক্রি খাতায় যোগ হয়েছে');

  Future<void> _advance(OnlineOrder o, OnlineOrderStatus next) =>
      _run(() => _service.updateStatus(o, next), 'অর্ডার ${next.label} হয়েছে');

  Future<void> _cancel(OnlineOrder o) async {
    final reason = await showCancelOrderDialog(context, o);
    if (reason == null) return;
    await _run(
      () => _service.updateStatus(o, OnlineOrderStatus.cancelled,
          cancelReason: reason),
      'অর্ডার বাতিল হয়েছে',
    );
  }

  @override
  Widget build(BuildContext context) {
    final o = _order;
    return Scaffold(
      backgroundColor: ColorPalette.gray100,
      appBar: GradientAppBar(
        title: Text(
          o == null ? 'অর্ডার' : '#${o.orderNumber}',
          style: GoogleFonts.anekBangla(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
      ),
      body: o == null
          ? Center(
              child: _loading
                  ? const CircularProgressIndicator(color: ColorPalette.blue600)
                  : Text('অর্ডারটি পাওয়া যায়নি',
                      style:
                          GoogleFonts.anekBangla(color: ColorPalette.gray600)),
            )
          : RefreshIndicator(
              color: ColorPalette.blue600,
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  _customerCard(o),
                  const SizedBox(height: 12),
                  _itemsCard(o),
                  const SizedBox(height: 12),
                  _paymentCard(o),
                  const SizedBox(height: 12),
                  _timelineCard(o),
                ],
              ),
            ),
      bottomNavigationBar: o == null ? null : _actions(o),
    );
  }

  Widget _card({required String title, required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColorPalette.gray200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: GoogleFonts.anekBangla(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: ColorPalette.gray800)),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  Widget _customerCard(OnlineOrder o) {
    return _card(title: 'কাস্টমার', children: [
      OrderInfoRow(
          icon: Icons.person_outline, text: o.customerName, bold: true),
      OrderInfoRow(
        icon: Icons.call_outlined,
        text: NumberFormatter.englishToBengali(o.customerPhone),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
            tooltip: 'কপি',
            icon: const Icon(Icons.copy, size: 18, color: ColorPalette.gray500),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: o.customerPhone));
              showTextToast('নম্বর কপি হয়েছে');
            },
          ),
          IconButton(
            tooltip: 'কল',
            icon: const Icon(Icons.call, size: 18, color: ColorPalette.blue600),
            onPressed: () => callCustomer(o.customerPhone),
          ),
        ]),
      ),
      OrderInfoRow(icon: Icons.location_on_outlined, text: o.customerAddress),
      if ((o.note ?? '').isNotEmpty)
        OrderInfoRow(icon: Icons.sticky_note_2_outlined, text: o.note!),
    ]);
  }

  Widget _itemsCard(OnlineOrder o) {
    TextStyle s(
            [FontWeight w = FontWeight.w500, Color c = ColorPalette.gray700]) =>
        GoogleFonts.anekBangla(fontSize: 14, fontWeight: w, color: c);
    Widget line(String label, double amount, {bool total = false}) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: [
            Expanded(
                child: Text(label,
                    style: s(total ? FontWeight.w700 : FontWeight.w500))),
            Text(NumberFormatter.formatCurrency(amount),
                style: s(total ? FontWeight.w700 : FontWeight.w600,
                    total ? ColorPalette.blue600 : ColorPalette.gray800)),
          ]),
        );

    return _card(
        title: 'পণ্য (${NumberFormatter.formatIntToBengali(o.itemCount)}টি)',
        children: [
          for (final i in o.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(i.productName,
                            style: s(FontWeight.w600, ColorPalette.gray800)),
                        Text(
                          '${NumberFormatter.formatIntToBengali(i.quantity)} × ${NumberFormatter.formatCurrency(i.unitPrice)}',
                          style: s(FontWeight.w400, ColorPalette.gray500),
                        ),
                      ]),
                ),
                Text(NumberFormatter.formatCurrency(i.lineTotal),
                    style: s(FontWeight.w600, ColorPalette.gray800)),
              ]),
            ),
          const Divider(height: 16),
          line('সাবটোটাল', o.subtotal),
          line('ডেলিভারি চার্জ', o.deliveryCharge),
          if (o.discount > 0) line('ডিসকাউন্ট', -o.discount),
          line('মোট', o.total, total: true),
        ]);
  }

  Widget _paymentCard(OnlineOrder o) {
    final risk = o.fraudRisk;
    String count(int n) => NumberFormatter.formatIntToBengali(n);
    return _card(title: 'পেমেন্ট ও ফ্রড চেক', children: [
      Wrap(spacing: 8, runSpacing: 8, children: [
        PaymentPill(order: o),
        FraudPill(order: o),
      ]),
      const SizedBox(height: 10),
      Text(
        o.priorOrderCount == 0
            ? 'এই নম্বর থেকে আগে কোনো অনলাইন অর্ডার আসেনি।'
            : 'এই নম্বর থেকে আগে ${count(o.priorOrderCount)}টি অর্ডার: '
                '${count(o.priorDeliveredCount)}টি ডেলিভারড, '
                '${count(o.priorCancelledCount)}টি বাতিল।'
                '${risk == FraudRisk.low ? '' : ' সাবধানে কনফার্ম করুন।'}',
        style:
            GoogleFonts.anekBangla(fontSize: 13, color: ColorPalette.gray600),
      ),
      if (o.saleId != null) ...[
        const SizedBox(height: 8),
        Row(children: [
          const Icon(Icons.receipt_long,
              size: 16, color: ColorPalette.green600),
          const SizedBox(width: 6),
          Expanded(
            child: Text('বেচা খাতায় বিক্রি হিসেবে যোগ হয়েছে',
                style: GoogleFonts.anekBangla(
                    fontSize: 13, color: ColorPalette.green600)),
          ),
        ]),
      ],
    ]);
  }

  Widget _timelineCard(OnlineOrder o) {
    final fmt = DateFormat('d MMM, h:mm a');
    final steps = <OnlineOrderStatus>[
      OnlineOrderStatus.newOrder,
      OnlineOrderStatus.confirmed,
      OnlineOrderStatus.shipped,
      OnlineOrderStatus.delivered,
    ];
    // A cancelled order ends at the step where it was cancelled.
    final shown = o.status == OnlineOrderStatus.cancelled
        ? [
            ...steps.where((s) => o.timeOf(s) != null),
            OnlineOrderStatus.cancelled,
          ]
        : steps;

    return _card(title: 'স্ট্যাটাস', children: [
      for (var i = 0; i < shown.length; i++)
        _TimelineStep(
          label: shown[i] == OnlineOrderStatus.newOrder
              ? 'অর্ডার এসেছে'
              : shown[i].label,
          time: o.timeOf(shown[i]) == null
              ? null
              : NumberFormatter.englishToBengali(
                  fmt.format(o.timeOf(shown[i])!)),
          done: o.timeOf(shown[i]) != null,
          cancelled: shown[i] == OnlineOrderStatus.cancelled,
          isLast: i == shown.length - 1,
          note: shown[i] == OnlineOrderStatus.cancelled ? o.cancelReason : null,
        ),
    ]);
  }

  Widget? _actions(OnlineOrder o) {
    final next = o.status.nextStatuses
        .where((s) => s != OnlineOrderStatus.cancelled)
        .toList();
    if (next.isEmpty) return null;
    final primary = next.first;
    final label = switch (primary) {
      OnlineOrderStatus.confirmed => 'কনফার্ম করুন',
      OnlineOrderStatus.shipped => 'শিপ করুন',
      OnlineOrderStatus.delivered => 'ডেলিভারড করুন',
      _ => primary.label,
    };
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        color: Colors.white,
        child: OrderActionButtons(
          busy: _busy,
          primaryLabel: label,
          onCancel: () => _cancel(o),
          onPrimary: () => primary == OnlineOrderStatus.confirmed
              ? _confirm(o)
              : _advance(o, primary),
          onCall: () => callCustomer(o.customerPhone),
        ),
      ),
    );
  }
}

class _TimelineStep extends StatelessWidget {
  const _TimelineStep({
    required this.label,
    required this.done,
    required this.cancelled,
    required this.isLast,
    this.time,
    this.note,
  });

  final String label;
  final String? time;
  final String? note;
  final bool done;
  final bool cancelled;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final color = cancelled
        ? ColorPalette.red600
        : done
            ? ColorPalette.blue600
            : ColorPalette.gray300;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Column(children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: done ? color : Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 2),
            ),
            child: done
                ? Icon(cancelled ? Icons.close : Icons.check,
                    size: 14, color: Colors.white)
                : null,
          ),
          if (!isLast)
            Expanded(
              child: Container(
                width: 2,
                color: done ? ColorPalette.blue600 : ColorPalette.gray200,
              ),
            ),
        ]),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: isLast ? 0 : 18),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label,
                  style: GoogleFonts.anekBangla(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: done
                        ? (cancelled
                            ? ColorPalette.red600
                            : ColorPalette.gray800)
                        : ColorPalette.gray400,
                  )),
              if (time != null)
                Text(time!,
                    style: GoogleFonts.anekBangla(
                        fontSize: 12, color: ColorPalette.gray500)),
              if ((note ?? '').isNotEmpty)
                Text('কারণ: $note',
                    style: GoogleFonts.anekBangla(
                        fontSize: 12, color: ColorPalette.gray600)),
            ]),
          ),
        ),
      ]),
    );
  }
}
