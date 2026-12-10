import 'package:wavezly/models/cart_item.dart';
import 'package:wavezly/models/product.dart';
import 'package:wavezly/models/sale.dart';

/// Lifecycle of a storefront order. The server enforces the same moves
/// (see `online_orders_before_update` in 20261214_online_orders.sql).
enum OnlineOrderStatus {
  newOrder('new', 'নতুন'),
  confirmed('confirmed', 'কনফার্মড'),
  shipped('shipped', 'শিপড'),
  delivered('delivered', 'ডেলিভারড'),
  cancelled('cancelled', 'বাতিল');

  const OnlineOrderStatus(this.value, this.label);

  /// Value stored in `online_orders.status`.
  final String value;

  /// Bangla label shown in tabs and on the timeline.
  final String label;

  static OnlineOrderStatus fromValue(String? value) =>
      OnlineOrderStatus.values.firstWhere(
        (s) => s.value == value,
        orElse: () => OnlineOrderStatus.newOrder,
      );

  /// Statuses this one may move to.
  List<OnlineOrderStatus> get nextStatuses {
    switch (this) {
      case OnlineOrderStatus.newOrder:
        return const [OnlineOrderStatus.confirmed, OnlineOrderStatus.cancelled];
      case OnlineOrderStatus.confirmed:
        return const [OnlineOrderStatus.shipped, OnlineOrderStatus.cancelled];
      case OnlineOrderStatus.shipped:
        return const [OnlineOrderStatus.delivered, OnlineOrderStatus.cancelled];
      case OnlineOrderStatus.delivered:
      case OnlineOrderStatus.cancelled:
        return const [];
    }
  }

  bool canMoveTo(OnlineOrderStatus next) => nextStatuses.contains(next);
}

enum FraudRisk {
  low('কম'),
  medium('মাঝারি'),
  high('বেশি');

  const FraudRisk(this.label);
  final String label;

  /// Buckets of the server's 0-100 score: < 25 low, 25-49 medium, >= 50 high.
  static FraudRisk fromScore(int score) {
    if (score >= 50) return FraudRisk.high;
    if (score >= 25) return FraudRisk.medium;
    return FraudRisk.low;
  }
}

class OnlineOrderItem {
  OnlineOrderItem({
    required this.id,
    required this.productName,
    required this.unitPrice,
    required this.quantity,
    required this.lineTotal,
    this.productId,
  });

  final String id;
  final String? productId;
  final String productName;
  final double unitPrice;
  final int quantity;
  final double lineTotal;

  factory OnlineOrderItem.fromMap(Map<String, dynamic> map) => OnlineOrderItem(
        id: map['id'] as String,
        productId: map['product_id'] as String?,
        productName: (map['product_name'] as String?) ?? '',
        unitPrice: _toDouble(map['unit_price']),
        quantity: _toInt(map['quantity']),
        lineTotal: _toDouble(map['line_total']),
      );
}

class OnlineOrder {
  OnlineOrder({
    required this.id,
    required this.orderNumber,
    required this.customerName,
    required this.customerPhone,
    required this.customerAddress,
    required this.status,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.subtotal,
    required this.deliveryCharge,
    required this.discount,
    required this.total,
    required this.createdAt,
    this.storeId,
    this.note,
    this.fraudScore = 0,
    this.priorOrderCount = 0,
    this.priorCancelledCount = 0,
    this.priorDeliveredCount = 0,
    this.saleId,
    this.cancelReason,
    this.confirmedAt,
    this.shippedAt,
    this.deliveredAt,
    this.cancelledAt,
    this.items = const [],
  });

  final String id;
  final String? storeId;
  final String orderNumber;
  final String customerName;
  final String customerPhone;
  final String customerAddress;
  final String? note;
  final OnlineOrderStatus status;

  /// 'cod' | 'bkash' | 'nagad'
  final String paymentMethod;

  /// 'unpaid' | 'paid' | 'refunded'
  final String paymentStatus;
  final double subtotal;
  final double deliveryCharge;
  final double discount;
  final double total;
  final int fraudScore;
  final int priorOrderCount;
  final int priorCancelledCount;
  final int priorDeliveredCount;
  final String? saleId;
  final String? cancelReason;
  final DateTime createdAt;
  final DateTime? confirmedAt;
  final DateTime? shippedAt;
  final DateTime? deliveredAt;
  final DateTime? cancelledAt;
  final List<OnlineOrderItem> items;

  FraudRisk get fraudRisk => FraudRisk.fromScore(fraudScore);

  bool get isPaid => paymentStatus == 'paid';

  int get itemCount => items.fold(0, (sum, i) => sum + i.quantity);

  /// e.g. "ক্যাশ অন ডেলিভারি", "বিকাশ পেইড".
  String get paymentLabel {
    switch (paymentMethod) {
      case 'bkash':
        return isPaid ? 'বিকাশ পেইড' : 'বিকাশ (বাকি)';
      case 'nagad':
        return isPaid ? 'নগদ পেইড' : 'নগদ (বাকি)';
      default:
        return isPaid ? 'ক্যাশ অন ডেলিভারি (পেইড)' : 'ক্যাশ অন ডেলিভারি';
    }
  }

  /// Time the order reached [s], or null when it has not.
  DateTime? timeOf(OnlineOrderStatus s) {
    switch (s) {
      case OnlineOrderStatus.newOrder:
        return createdAt;
      case OnlineOrderStatus.confirmed:
        return confirmedAt;
      case OnlineOrderStatus.shipped:
        return shippedAt;
      case OnlineOrderStatus.delivered:
        return deliveredAt;
      case OnlineOrderStatus.cancelled:
        return cancelledAt;
    }
  }

  factory OnlineOrder.fromMap(Map<String, dynamic> map) {
    final rawItems = map['online_order_items'];
    return OnlineOrder(
      id: map['id'] as String,
      storeId: map['store_id'] as String?,
      orderNumber: (map['order_number'] as String?) ?? '',
      customerName: (map['customer_name'] as String?) ?? '',
      customerPhone: (map['customer_phone'] as String?) ?? '',
      customerAddress: (map['customer_address'] as String?) ?? '',
      note: map['note'] as String?,
      status: OnlineOrderStatus.fromValue(map['status'] as String?),
      paymentMethod: (map['payment_method'] as String?) ?? 'cod',
      paymentStatus: (map['payment_status'] as String?) ?? 'unpaid',
      subtotal: _toDouble(map['subtotal']),
      deliveryCharge: _toDouble(map['delivery_charge']),
      discount: _toDouble(map['discount']),
      total: _toDouble(map['total']),
      fraudScore: _toInt(map['fraud_score']),
      priorOrderCount: _toInt(map['prior_order_count']),
      priorCancelledCount: _toInt(map['prior_cancelled_count']),
      priorDeliveredCount: _toInt(map['prior_delivered_count']),
      saleId: map['sale_id'] as String?,
      cancelReason: map['cancel_reason'] as String?,
      createdAt: _toDate(map['created_at']) ?? DateTime.now(),
      confirmedAt: _toDate(map['confirmed_at']),
      shippedAt: _toDate(map['shipped_at']),
      deliveredAt: _toDate(map['delivered_at']),
      cancelledAt: _toDate(map['cancelled_at']),
      items: rawItems is List
          ? rawItems
              .map((e) => OnlineOrderItem.fromMap(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }

  /// The sale recorded when the order is confirmed. A paid bKash/Nagad order
  /// is a mobile payment; cash on delivery is recorded as a cash sale (the
  /// rider collects it), so it does not need a customer due account.
  Sale toSale() => Sale(
        totalAmount: total,
        subtotal: total,
        taxAmount: 0,
        customerName: customerName,
        customerPhone: customerPhone,
        paymentMethod:
            (paymentMethod == 'bkash' || paymentMethod == 'nagad') && isPaid
                ? paymentMethod
                : 'cash',
        paymentStatus: 'paid',
        notes: 'অনলাইন অর্ডার $orderNumber'
            '${deliveryCharge > 0 ? ' (ডেলিভারি চার্জ সহ)' : ''}',
      );

  /// Cart lines for the sale. The delivery charge is part of the sale total
  /// but not a product line.
  List<CartItem> toCartItems() => items
      .map((i) => CartItem(
            product: Product(
              id: i.productId,
              name: i.productName,
              salePrice: i.unitPrice,
            ),
            quantity: i.quantity,
          ))
      .toList();

  /// productId -> quantity to take out of stock.
  Map<String, int> stockDeductions() {
    final result = <String, int>{};
    for (final i in items) {
      final id = i.productId;
      if (id == null || id.isEmpty) continue;
      result[id] = (result[id] ?? 0) + i.quantity;
    }
    return result;
  }
}

double _toDouble(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? 0;
  return 0;
}

int _toInt(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? 0;
  return 0;
}

DateTime? _toDate(dynamic v) {
  if (v is String && v.isNotEmpty) return DateTime.tryParse(v)?.toLocal();
  return null;
}
