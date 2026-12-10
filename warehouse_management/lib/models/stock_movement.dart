/// Kinds of stock movement recorded in the `stock_movements` ledger.
class StockMovementType {
  static const String sale = 'sale';
  static const String purchase = 'purchase';
  static const String saleReturn = 'return';
  static const String adjustment = 'adjustment';
  static const String opening = 'opening';

  /// Stock reversed or re-applied when a sale or purchase moves into or out
  /// of the recycle bin.
  static const String recycleBin = 'recycle_bin';
}

/// Quantity of one product before and after a stock write.
class StockChange {
  const StockChange({
    required this.productId,
    required this.productName,
    required this.before,
    required this.after,
  });

  final String productId;
  final String productName;
  final int before;
  final int after;

  int get delta => after - before;
}

/// One row of the append-only stock ledger.
class StockMovement {
  StockMovement({
    required this.id,
    required this.userId,
    required this.productName,
    required this.quantityChange,
    required this.type,
    required this.createdAt,
    this.productId,
    this.qtyBefore,
    this.qtyAfter,
    this.referenceId,
    this.referenceLabel,
    this.note,
    this.createdByName,
  });

  final String id;
  final String userId;
  final String? productId;
  final String productName;
  final int quantityChange;
  final int? qtyBefore;
  final int? qtyAfter;
  final String type;
  final String? referenceId;
  final String? referenceLabel;
  final String? note;
  final String? createdByName;
  final DateTime createdAt;

  factory StockMovement.fromMap(Map<String, dynamic> map) {
    int? asInt(dynamic v) => v is num ? v.toInt() : int.tryParse('$v');
    return StockMovement(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      productId: map['product_id'] as String?,
      productName: (map['product_name'] as String?) ?? '',
      quantityChange: asInt(map['quantity_change']) ?? 0,
      qtyBefore: asInt(map['qty_before']),
      qtyAfter: asInt(map['qty_after']),
      type: (map['type'] as String?) ?? StockMovementType.adjustment,
      referenceId: map['reference_id'] as String?,
      referenceLabel: map['reference_label'] as String?,
      note: map['note'] as String?,
      createdByName: map['created_by_name'] as String?,
      createdAt:
          DateTime.tryParse('${map['created_at']}')?.toLocal() ?? DateTime.now(),
    );
  }

  /// Snake-case map whose keys match the Supabase columns exactly
  /// (the sync push sends it as-is).
  Map<String, dynamic> toMap() {
    final created = createdAt.toUtc().toIso8601String();
    return {
      'id': id,
      'user_id': userId,
      'product_id': productId,
      'product_name': productName,
      'quantity_change': quantityChange,
      'qty_before': qtyBefore,
      'qty_after': qtyAfter,
      'type': type,
      'reference_id': referenceId,
      'reference_label': referenceLabel,
      'note': note,
      'created_by_name': createdByName,
      'created_at': created,
      'updated_at': created,
    };
  }
}
