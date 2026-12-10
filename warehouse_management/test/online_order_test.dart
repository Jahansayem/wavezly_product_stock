import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/models/online_order.dart';
import 'package:wavezly/screens/online_shop/order_list_screen.dart';

Map<String, dynamic> _row({
  String status = 'new',
  String paymentMethod = 'cod',
  String paymentStatus = 'unpaid',
  int fraudScore = 0,
  int priorCancelled = 0,
}) =>
    {
      'id': '11111111-1111-4111-8111-111111111111',
      'store_id': '22222222-2222-4222-8222-222222222222',
      'order_number': 'O-20261214-ABC123',
      'customer_name': 'রফিকুল ইসলাম',
      'customer_phone': '01711234567',
      'customer_address': 'ঢাকা, মিরপুর ১০',
      'status': status,
      'payment_method': paymentMethod,
      'payment_status': paymentStatus,
      'subtotal': '1790.00',
      'delivery_charge': 60,
      'discount': 0,
      'total': 1850,
      'fraud_score': fraudScore,
      'prior_order_count': 4,
      'prior_cancelled_count': priorCancelled,
      'prior_delivered_count': 1,
      'created_at': '2026-12-14T10:00:00+00:00',
      'confirmed_at': null,
      'online_order_items': [
        {
          'id': 'a',
          'product_id': '33333333-3333-4333-8333-333333333333',
          'product_name': 'চাল ৫ কেজি',
          'unit_price': 650,
          'quantity': 2,
          'line_total': 1300,
        },
        {
          'id': 'b',
          'product_id': '44444444-4444-4444-8444-444444444444',
          'product_name': 'তেল',
          'unit_price': '245',
          'quantity': 2,
          'line_total': 490,
        },
      ],
    };

void main() {
  group('OnlineOrder.fromMap', () {
    test('parses numbers given as strings or nums and nested items', () {
      final o = OnlineOrder.fromMap(_row());
      expect(o.subtotal, 1790);
      expect(o.deliveryCharge, 60);
      expect(o.total, 1850);
      expect(o.status, OnlineOrderStatus.newOrder);
      expect(o.items, hasLength(2));
      expect(o.items[1].unitPrice, 245);
      expect(o.itemCount, 4);
      expect(o.confirmedAt, isNull);
      expect(o.timeOf(OnlineOrderStatus.newOrder), o.createdAt);
    });

    test('unknown status falls back to new', () {
      expect(OnlineOrderStatus.fromValue('weird'), OnlineOrderStatus.newOrder);
    });
  });

  group('status lifecycle', () {
    test('matches the server transitions', () {
      const s = OnlineOrderStatus.values;
      final allowed = {
        for (final from in s)
          from.value: [
            for (final to in s)
              if (from.canMoveTo(to)) to.value
          ],
      };
      expect(allowed, {
        'new': ['confirmed', 'cancelled'],
        'confirmed': ['shipped', 'cancelled'],
        'shipped': ['delivered', 'cancelled'],
        'delivered': <String>[],
        'cancelled': <String>[],
      });
    });

    test('labels are Bangla', () {
      expect(OnlineOrderStatus.values.map((s) => s.label),
          ['নতুন', 'কনফার্মড', 'শিপড', 'ডেলিভারড', 'বাতিল']);
    });
  });

  test('fraud risk buckets', () {
    expect(FraudRisk.fromScore(0), FraudRisk.low);
    expect(FraudRisk.fromScore(24), FraudRisk.low);
    expect(FraudRisk.fromScore(25), FraudRisk.medium);
    expect(FraudRisk.fromScore(49), FraudRisk.medium);
    expect(FraudRisk.fromScore(50), FraudRisk.high);
    expect(FraudRisk.fromScore(100), FraudRisk.high);
    expect(OnlineOrder.fromMap(_row(fraudScore: 75)).fraudRisk, FraudRisk.high);
  });

  group('confirm payload', () {
    test('cash on delivery becomes a paid cash sale of the order total', () {
      final o = OnlineOrder.fromMap(_row());
      final sale = o.toSale();
      expect(sale.totalAmount, 1850);
      expect(sale.paymentMethod, 'cash');
      expect(sale.paymentStatus, 'paid');
      expect(sale.customerName, 'রফিকুল ইসলাম');
      expect(sale.customerPhone, '01711234567');
      expect(sale.notes, contains('O-20261214-ABC123'));
    });

    test('paid bKash keeps its method', () {
      final o = OnlineOrder.fromMap(
          _row(paymentMethod: 'bkash', paymentStatus: 'paid'));
      expect(o.toSale().paymentMethod, 'bkash');
      expect(o.paymentLabel, 'বিকাশ পেইড');
    });

    test('cart items and stock deductions follow the order items', () {
      final o = OnlineOrder.fromMap(_row());
      final cart = o.toCartItems();
      expect(cart.map((c) => c.product.id), o.items.map((i) => i.productId));
      expect(cart.first.quantity, 2);
      expect(cart.first.product.salePrice, 650);
      expect(o.stockDeductions(), {
        '33333333-3333-4333-8333-333333333333': 2,
        '44444444-4444-4444-8444-444444444444': 2,
      });
    });
  });

  test('relative time in Bangla', () {
    final now = DateTime(2026, 12, 14, 12);
    expect(relativeTimeBn(now.subtract(const Duration(seconds: 20)), now: now),
        'এইমাত্র');
    expect(relativeTimeBn(now.subtract(const Duration(minutes: 10)), now: now),
        '১০ মিনিট আগে');
    expect(relativeTimeBn(now.subtract(const Duration(hours: 2)), now: now),
        '২ ঘণ্টা আগে');
    expect(relativeTimeBn(now.subtract(const Duration(days: 3)), now: now),
        '৩ দিন আগে');
  });
}
