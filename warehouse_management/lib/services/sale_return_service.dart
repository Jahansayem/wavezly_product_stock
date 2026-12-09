import 'dart:convert';

import 'package:uuid/uuid.dart';
import 'package:wavezly/config/database_config.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/models/sale.dart';
import 'package:wavezly/models/stock_movement.dart';
import 'package:wavezly/repositories/product_repository.dart';
import 'package:wavezly/services/billing_access_service.dart';

/// One sold line that can be returned.
class ReturnableSaleItem {
  const ReturnableSaleItem({
    required this.id,
    required this.productName,
    this.productId,
    required this.quantity,
    required this.unitPrice,
    required this.unitCost,
  });

  final String id;
  final String productName;
  final String? productId;
  final int quantity;
  final double unitPrice;
  final double unitCost;
}

/// Records sales returns (বিক্রি ফেরত) in the local sale_returns table and
/// puts the returned quantities back into stock.
class SaleReturnService {
  SaleReturnService({ProductRepository? productRepository})
      : _productRepository = productRepository ?? ProductRepository();

  final ProductRepository _productRepository;

  String get _userId {
    final id = SupabaseConfig.client.auth.currentUser?.id;
    if (id == null || id.isEmpty) {
      throw Exception('লগইন করা ব্যবহারকারী পাওয়া যায়নি');
    }
    return id;
  }

  /// Sold lines of [saleId] with the quantity still returnable and the
  /// product's buy price.
  Future<List<ReturnableSaleItem>> getReturnableItems(Sale sale) async {
    final userId = _userId;
    final db = DatabaseConfig.database;
    final rows = await db.rawQuery('''
      SELECT
        si.id,
        si.product_name,
        COALESCE(si.product_id,
          (SELECT p.id FROM products p
            WHERE p.user_id = ? AND p.name = si.product_name LIMIT 1)
        ) AS product_id,
        COALESCE(si.quantity, 0) AS quantity,
        COALESCE(si.unit_price, 0) AS unit_price
      FROM sale_items si
      WHERE si.sale_id = ?
    ''', [userId, sale.id]);

    final alreadyReturned = await _returnedQuantities(sale.id!);
    final items = <ReturnableSaleItem>[];
    for (final row in rows) {
      final id = row['id'] as String;
      final remaining = ((row['quantity'] as num?)?.toInt() ?? 0) -
          (alreadyReturned[id] ?? 0);
      if (remaining <= 0) continue;
      final productId = row['product_id'] as String?;
      items.add(
        ReturnableSaleItem(
          id: id,
          productName: (row['product_name'] as String?) ?? 'পণ্য',
          productId: productId,
          quantity: remaining,
          unitPrice: (row['unit_price'] as num?)?.toDouble() ?? 0,
          unitCost: await _productCost(productId),
        ),
      );
    }
    return items;
  }

  Future<Map<String, int>> _returnedQuantities(String saleId) async {
    final rows = await DatabaseConfig.database.query(
      'sale_returns',
      columns: ['items_json'],
      where: 'sale_id = ?',
      whereArgs: [saleId],
    );
    final result = <String, int>{};
    for (final row in rows) {
      final raw = row['items_json'] as String?;
      if (raw == null || raw.isEmpty) continue;
      for (final item in jsonDecode(raw) as List) {
        final map = Map<String, dynamic>.from(item as Map);
        final id = map['sale_item_id'] as String?;
        if (id == null) continue;
        result[id] =
            (result[id] ?? 0) + ((map['quantity'] as num?)?.toInt() ?? 0);
      }
    }
    return result;
  }

  Future<double> _productCost(String? productId) async {
    if (productId == null) return 0;
    final rows = await DatabaseConfig.database.query(
      'products',
      columns: ['cost'],
      where: 'id = ?',
      whereArgs: [productId],
      limit: 1,
    );
    if (rows.isEmpty) return 0;
    return (rows.first['cost'] as num?)?.toDouble() ?? 0;
  }

  /// Saves a return of [quantities] (sale item id → quantity) from [sale]
  /// and restocks the products. Returns the refunded amount.
  Future<double> createReturn({
    required Sale sale,
    required List<ReturnableSaleItem> items,
    required Map<String, int> quantities,
    String? note,
  }) async {
    await BillingAccessService.instance.ensureCanWrite();
    final userId = _userId;

    final lines = <Map<String, dynamic>>[];
    var amount = 0.0;
    var profit = 0.0;
    for (final item in items) {
      final qty = quantities[item.id] ?? 0;
      if (qty <= 0) continue;
      if (qty > item.quantity) {
        throw Exception(
            '${item.productName}: বিক্রির চেয়ে বেশি ফেরত নেওয়া যাবে না');
      }
      amount += qty * item.unitPrice;
      profit += qty * (item.unitPrice - item.unitCost);
      lines.add({
        'sale_item_id': item.id,
        'product_id': item.productId,
        'product_name': item.productName,
        'quantity': qty,
        'unit_price': item.unitPrice,
        'unit_cost': item.unitCost,
      });
    }
    if (lines.isEmpty) {
      throw Exception('ফেরত নেওয়ার জন্য অন্তত একটি পণ্য বেছে নিন');
    }

    final now = DateTime.now().toIso8601String();
    await DatabaseConfig.database.insert('sale_returns', {
      'id': const Uuid().v4(),
      'user_id': userId,
      'sale_id': sale.id,
      'sale_number': sale.saleNumber,
      'customer_id': sale.customerId,
      'customer_name': sale.customerName,
      'amount': amount,
      'profit_reversed': profit,
      'items_json': jsonEncode(lines),
      'note': (note == null || note.trim().isEmpty) ? null : note.trim(),
      'return_date': now,
      'created_at': now,
      'is_synced': 0,
    });

    // Put returned goods back into stock (synced through the product repo).
    for (final line in lines) {
      final productId = line['product_id'] as String?;
      if (productId == null) continue;
      final rows = await DatabaseConfig.database.query(
        'products',
        columns: ['quantity'],
        where: 'id = ? AND user_id = ?',
        whereArgs: [productId, userId],
        limit: 1,
      );
      if (rows.isEmpty) continue;
      final current = (rows.first['quantity'] as num?)?.toInt() ?? 0;
      await _productRepository.updateProductQuantity(
        productId,
        current + (line['quantity'] as int),
        movementType: StockMovementType.saleReturn,
        referenceId: sale.id,
        referenceLabel: sale.saleNumber,
        note: note,
      );
    }

    return amount;
  }
}
