import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/models/online_order.dart';
import 'package:wavezly/services/product_service.dart';
import 'package:wavezly/services/sales_service.dart';
import 'package:wavezly/sync/connectivity_service.dart';

/// Storefront orders (`online_orders`). Server-only like `online_stores`:
/// read and updated directly on Supabase; RLS limits rows to the shop owner
/// and the owner's staff.
class OnlineOrderService {
  static final OnlineOrderService _instance = OnlineOrderService._internal();
  factory OnlineOrderService() => _instance;
  OnlineOrderService._internal();

  static const String _table = 'online_orders';
  static const String _select = '*, online_order_items(*)';

  SupabaseClient get _supabase => SupabaseConfig.client;

  final StreamController<void> _changes = StreamController<void>.broadcast();

  /// Fires when an order is added or changed (realtime or local action).
  Stream<void> get changes => _changes.stream;

  void notifyChanged() {
    if (!_changes.isClosed) _changes.add(null);
  }

  /// Orders placed in [from]..[to], newest first; all statuses when
  /// [status] is null.
  Future<List<OnlineOrder>> fetchOrders({
    OnlineOrderStatus? status,
    required DateTime from,
    required DateTime to,
  }) async {
    var query = _supabase
        .from(_table)
        .select(_select)
        .gte('created_at', from.toUtc().toIso8601String())
        .lte('created_at', to.toUtc().toIso8601String());
    if (status != null) query = query.eq('status', status.value);
    final rows = await query.order('created_at', ascending: false);
    return rows.map((r) => OnlineOrder.fromMap(r)).toList();
  }

  /// Number of orders in each status for the period.
  Future<Map<OnlineOrderStatus, int>> statusCounts({
    required DateTime from,
    required DateTime to,
  }) async {
    final rows = await _supabase
        .from(_table)
        .select('status')
        .gte('created_at', from.toUtc().toIso8601String())
        .lte('created_at', to.toUtc().toIso8601String());
    final counts = {for (final s in OnlineOrderStatus.values) s: 0};
    for (final r in rows) {
      final s = OnlineOrderStatus.fromValue(r['status'] as String?);
      counts[s] = counts[s]! + 1;
    }
    return counts;
  }

  /// Number of orders still waiting for the owner (status new).
  Future<int> countNewOrders() async {
    final rows = await _supabase
        .from(_table)
        .select('id')
        .eq('status', OnlineOrderStatus.newOrder.value);
    return rows.length;
  }

  Future<OnlineOrder?> fetchOrder(String id) async {
    final row =
        await _supabase.from(_table).select(_select).eq('id', id).maybeSingle();
    return row == null ? null : OnlineOrder.fromMap(row);
  }

  /// Moves [order] to [next]. The server rejects moves the lifecycle does
  /// not allow. Use [confirmOrder] to confirm.
  Future<OnlineOrder> updateStatus(
    OnlineOrder order,
    OnlineOrderStatus next, {
    String? cancelReason,
  }) async {
    if (!order.status.canMoveTo(next)) {
      throw Exception('এই অর্ডারটি ${next.label} করা যাবে না।');
    }
    _ensureOnline();
    final row = await _supabase
        .from(_table)
        .update({
          'status': next.value,
          if (next == OnlineOrderStatus.cancelled)
            'cancel_reason': (cancelReason ?? '').trim().isEmpty
                ? null
                : cancelReason!.trim(),
          if (next == OnlineOrderStatus.delivered &&
              order.paymentMethod == 'cod')
            'payment_status': 'paid',
        })
        .eq('id', order.id)
        .eq('status', order.status.value)
        .select(_select)
        .maybeSingle();
    if (row == null) {
      throw Exception('অর্ডারটি অন্য কেউ আপডেট করেছে। রিফ্রেশ করে দেখুন।');
    }
    notifyChanged();
    return OnlineOrder.fromMap(row);
  }

  /// Confirms a new order: records it as a sale (it then shows in বেচা খাতা
  /// and takes the items out of stock) and moves the order to confirmed.
  ///
  /// The sale uses the order's id, so a retry after a failed status update
  /// finds the sale already recorded and never sells the stock twice.
  Future<OnlineOrder> confirmOrder(OnlineOrder order) async {
    if (order.status != OnlineOrderStatus.newOrder) {
      throw Exception('শুধু নতুন অর্ডার কনফার্ম করা যায়।');
    }
    if (order.items.isEmpty) {
      throw Exception('অর্ডারে কোনো পণ্য নেই।');
    }
    _ensureOnline();

    final salesService = SalesService();
    final saleId = order.saleId ?? order.id;
    final alreadyRecorded = await _saleExists(salesService, saleId);

    if (!alreadyRecorded) {
      final sale = order.toSale()..id = saleId;
      await salesService.processSale(sale, order.toCartItems());
      try {
        await ProductService().applyLocalStockDeductions(
          order.stockDeductions(),
          saleId: saleId,
          saleNumber: sale.saleNumber,
        );
      } catch (e) {
        // Same as the sales screen: the sale stands even if the local stock
        // update fails.
        print('⚠️ [OnlineOrderService] stock deduction failed: $e');
      }
    }

    final row = await _supabase
        .from(_table)
        .update({
          'status': OnlineOrderStatus.confirmed.value,
          'sale_id': saleId,
        })
        .eq('id', order.id)
        .eq('status', OnlineOrderStatus.newOrder.value)
        .select(_select)
        .maybeSingle();
    notifyChanged();
    if (row == null) {
      // Someone else moved it meanwhile; return the current state.
      return (await fetchOrder(order.id)) ?? order;
    }
    return OnlineOrder.fromMap(row);
  }

  Future<bool> _saleExists(SalesService service, String saleId) async {
    try {
      await service.getSaleById(saleId);
      return true;
    } catch (_) {
      return false;
    }
  }

  void _ensureOnline() {
    if (!ConnectivityService().isOnline) {
      throw Exception('ইন্টারনেট সংযোগ নেই। সংযোগ চালু করে আবার চেষ্টা করুন।');
    }
  }
}
