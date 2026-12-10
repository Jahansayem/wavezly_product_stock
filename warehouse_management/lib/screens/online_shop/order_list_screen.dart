import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/functions/toast.dart';
import 'package:wavezly/models/online_order.dart';
import 'package:wavezly/screens/online_shop/order_detail_screen.dart';
import 'package:wavezly/screens/online_shop/order_widgets.dart';
import 'package:wavezly/services/online_order_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/widgets/gradient_app_bar.dart';

/// অর্ডার লিস্ট: storefront orders by status, with a period filter, and
/// quick বাতিল / কনফার্ম / call actions on each card. Updates live through
/// [OnlineOrderService.changes] (fed by the realtime channel).
class OrderListScreen extends StatefulWidget {
  const OrderListScreen({super.key});

  @override
  State<OrderListScreen> createState() => _OrderListScreenState();
}

enum _Period { today, week, month, custom }

class _OrderListScreenState extends State<OrderListScreen>
    with SingleTickerProviderStateMixin {
  static const _tabs = [
    OnlineOrderStatus.newOrder,
    OnlineOrderStatus.confirmed,
    OnlineOrderStatus.shipped,
    OnlineOrderStatus.delivered,
    OnlineOrderStatus.cancelled,
  ];

  final OnlineOrderService _service = OnlineOrderService();
  late final TabController _tabController;
  StreamSubscription<void>? _sub;
  Timer? _reloadDebounce;

  _Period _period = _Period.month;
  late DateTime _from;
  late DateTime _to;

  List<OnlineOrder>? _orders;
  Map<OnlineOrderStatus, int> _counts = {};
  String? _error;
  final Set<String> _busyIds = {};

  bool _searching = false;
  final TextEditingController _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this)
      ..addListener(() {
        if (!_tabController.indexIsChanging) _load();
      });
    _setRange(_Period.month);
    _load();
    _sub = _service.changes.listen((_) {
      _reloadDebounce?.cancel();
      _reloadDebounce = Timer(const Duration(milliseconds: 400), _load);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _reloadDebounce?.cancel();
    _tabController.dispose();
    _search.dispose();
    super.dispose();
  }

  OnlineOrderStatus get _status => _tabs[_tabController.index];

  void _setRange(_Period p, [DateTimeRange? custom]) {
    final now = DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    _period = p;
    switch (p) {
      case _Period.today:
        _from = DateTime(now.year, now.month, now.day);
        _to = endOfToday;
      case _Period.week:
        _from = DateTime(now.year, now.month, now.day)
            .subtract(const Duration(days: 6));
        _to = endOfToday;
      case _Period.month:
        _from = DateTime(now.year, now.month, now.day)
            .subtract(const Duration(days: 29));
        _to = endOfToday;
      case _Period.custom:
        _from = custom!.start;
        _to = DateTime(
            custom.end.year, custom.end.month, custom.end.day, 23, 59, 59);
    }
  }

  Future<void> _load() async {
    final status = _status;
    try {
      final results = await Future.wait([
        _service.fetchOrders(status: status, from: _from, to: _to),
        _service.statusCounts(from: _from, to: _to),
      ]);
      if (!mounted || status != _status) return;
      setState(() {
        _orders = results[0] as List<OnlineOrder>;
        _counts = results[1] as Map<OnlineOrderStatus, int>;
        _error = null;
      });
    } catch (e) {
      debugPrint('OrderListScreen load error: $e');
      if (mounted) {
        setState(() {
          _orders ??= const [];
          _error = 'অর্ডার লোড করা যায়নি। ইন্টারনেট সংযোগ দেখুন।';
        });
      }
    }
  }

  Future<void> _selectPeriod(_Period p) async {
    if (p == _Period.custom) {
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2024),
        lastDate: DateTime.now(),
        initialDateRange: DateTimeRange(start: _from, end: _to),
      );
      if (picked == null) return;
      setState(() => _setRange(p, picked));
    } else {
      setState(() => _setRange(p));
    }
    setState(() => _orders = null);
    _load();
  }

  Future<void> _act(
      OnlineOrder o, Future<OnlineOrder> Function() action, String done) async {
    setState(() => _busyIds.add(o.id));
    try {
      await action();
      showTextToast(done);
    } catch (e) {
      showTextToast(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busyIds.remove(o.id));
      _load();
    }
  }

  void _primary(OnlineOrder o) {
    switch (o.status) {
      case OnlineOrderStatus.newOrder:
        _act(o, () => _service.confirmOrder(o),
            'অর্ডার কনফার্ম হয়েছে, বেচা খাতায় যোগ হয়েছে');
      case OnlineOrderStatus.confirmed:
        _act(o, () => _service.updateStatus(o, OnlineOrderStatus.shipped),
            'অর্ডার শিপড হয়েছে');
      case OnlineOrderStatus.shipped:
        _act(o, () => _service.updateStatus(o, OnlineOrderStatus.delivered),
            'অর্ডার ডেলিভারড হয়েছে');
      default:
        break;
    }
  }

  Future<void> _cancel(OnlineOrder o) async {
    final reason = await showCancelOrderDialog(context, o);
    if (reason == null) return;
    await _act(
      o,
      () => _service.updateStatus(o, OnlineOrderStatus.cancelled,
          cancelReason: reason),
      'অর্ডার বাতিল হয়েছে',
    );
  }

  Future<void> _open(OnlineOrder o) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrderDetailScreen(orderId: o.id, initial: o),
      ),
    );
    if (mounted) _load();
  }

  List<OnlineOrder> get _visible {
    final all = _orders ?? const <OnlineOrder>[];
    final q =
        NumberFormatter.bengaliToEnglish(_search.text.trim().toLowerCase());
    if (q.isEmpty) return all;
    return all
        .where((o) =>
            o.orderNumber.toLowerCase().contains(q) ||
            o.customerName.toLowerCase().contains(q) ||
            o.customerPhone.contains(q))
        .toList();
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorPalette.gray100,
      appBar: GradientAppBar(
        title: _searching
            ? TextField(
                controller: _search,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                style: GoogleFonts.anekBangla(fontSize: 16),
                decoration: InputDecoration(
                  hintText: 'নাম, ফোন বা অর্ডার নম্বর',
                  hintStyle: GoogleFonts.anekBangla(color: Colors.black45),
                  border: InputBorder.none,
                ),
              )
            : Text(
                'অর্ডার লিস্ট',
                style: GoogleFonts.anekBangla(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
        actions: [
          IconButton(
            icon: Icon(_searching ? Icons.close : Icons.search,
                color: Colors.black87),
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) _search.clear();
            }),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: ColorPalette.blue600,
              unselectedLabelColor: ColorPalette.gray700,
              indicatorColor: ColorPalette.blue600,
              indicatorWeight: 3,
              labelStyle: GoogleFonts.anekBangla(
                  fontSize: 15, fontWeight: FontWeight.w700),
              unselectedLabelStyle: GoogleFonts.anekBangla(
                  fontSize: 15, fontWeight: FontWeight.w600),
              tabs: [
                for (final s in _tabs)
                  Tab(
                    text: (_counts[s] ?? 0) > 0
                        ? '${s.label} (${NumberFormatter.formatIntToBengali(_counts[s]!)})'
                        : s.label,
                  ),
              ],
            ),
          ),
          const Divider(height: 1, color: ColorPalette.gray200),
          _periodChips(),
          if (_error != null)
            Container(
              width: double.infinity,
              color: const Color(0xFFFEE2E2),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(_error!,
                  style: GoogleFonts.anekBangla(
                      fontSize: 13, color: ColorPalette.red600)),
            ),
          Expanded(child: _list()),
        ],
      ),
    );
  }

  Widget _periodChips() {
    Widget chip(_Period p, String label, {IconData? icon}) {
      final selected = _period == p;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _selectPeriod(p),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? ColorPalette.blue50 : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color:
                      selected ? ColorPalette.blue600 : ColorPalette.gray200),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: ColorPalette.gray700),
                const SizedBox(width: 4),
              ],
              Text(label,
                  style: GoogleFonts.anekBangla(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color:
                        selected ? ColorPalette.blue600 : ColorPalette.gray800,
                  )),
            ]),
          ),
        ),
      );
    }

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          chip(_Period.today, 'আজ'),
          chip(_Period.week, '৭ দিন'),
          chip(_Period.month, '৩০ দিন'),
          chip(_Period.custom, 'কাস্টম', icon: Icons.calendar_today),
        ]),
      ),
    );
  }

  Widget _list() {
    if (_orders == null) {
      return const Center(
          child: CircularProgressIndicator(color: ColorPalette.blue600));
    }
    final orders = _visible;
    return RefreshIndicator(
      color: ColorPalette.blue600,
      onRefresh: _load,
      child: orders.isEmpty
          ? ListView(children: [
              const SizedBox(height: 120),
              const Icon(Icons.receipt_long_outlined,
                  size: 56, color: ColorPalette.gray300),
              const SizedBox(height: 12),
              Center(
                child: Text('এই সময়ে কোনো ${_status.label} অর্ডার নেই',
                    style: GoogleFonts.anekBangla(
                        fontSize: 15, color: ColorPalette.gray500)),
              ),
            ])
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: orders.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) => _OrderCard(
                order: orders[i],
                busy: _busyIds.contains(orders[i].id),
                onTap: () => _open(orders[i]),
                onPrimary: () => _primary(orders[i]),
                onCancel: () => _cancel(orders[i]),
              ),
            ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.busy,
    required this.onTap,
    required this.onPrimary,
    required this.onCancel,
  });

  final OnlineOrder order;
  final bool busy;
  final VoidCallback onTap;
  final VoidCallback onPrimary;
  final VoidCallback onCancel;

  String? get _primaryLabel => switch (order.status) {
        OnlineOrderStatus.newOrder => 'কনফার্ম করুন',
        OnlineOrderStatus.confirmed => 'শিপ করুন',
        OnlineOrderStatus.shipped => 'ডেলিভারড',
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final o = order;
    final primaryLabel = _primaryLabel;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ColorPalette.gray200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Text('#${o.orderNumber}',
                      style: GoogleFonts.anekBangla(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: ColorPalette.gray900)),
                ),
                Text(relativeTimeBn(o.createdAt),
                    style: GoogleFonts.anekBangla(
                        fontSize: 12, color: ColorPalette.gray600)),
              ]),
              const SizedBox(height: 8),
              OrderInfoRow(
                  icon: Icons.person_outline, text: o.customerName, bold: true),
              OrderInfoRow(
                  icon: Icons.call_outlined,
                  text: NumberFormatter.englishToBengali(o.customerPhone)),
              OrderInfoRow(
                  icon: Icons.location_on_outlined, text: o.customerAddress),
              const Divider(height: 24, color: ColorPalette.gray200),
              Row(children: [
                const Icon(Icons.shopping_bag_outlined,
                    size: 18, color: ColorPalette.gray600),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                      '${NumberFormatter.formatIntToBengali(o.itemCount)}টি পণ্য',
                      style: GoogleFonts.anekBangla(
                          fontSize: 14, color: ColorPalette.gray700)),
                ),
                Text(NumberFormatter.formatCurrency(o.total),
                    style: GoogleFonts.anekBangla(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: ColorPalette.blue600)),
              ]),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 6, children: [
                PaymentPill(order: o),
                FraudPill(order: o),
              ]),
              if (primaryLabel != null) ...[
                const SizedBox(height: 14),
                OrderActionButtons(
                  busy: busy,
                  primaryLabel: primaryLabel,
                  onPrimary: onPrimary,
                  onCancel: onCancel,
                  onCall: () => callCustomer(o.customerPhone),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// "১০ মিনিট আগে", "২ ঘণ্টা আগে", "৩ দিন আগে".
String relativeTimeBn(DateTime time, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(time);
  String n(int v) => NumberFormatter.formatIntToBengali(v);
  if (diff.inMinutes < 1) return 'এইমাত্র';
  if (diff.inHours < 1) return '${n(diff.inMinutes)} মিনিট আগে';
  if (diff.inDays < 1) return '${n(diff.inHours)} ঘণ্টা আগে';
  return '${n(diff.inDays)} দিন আগে';
}
