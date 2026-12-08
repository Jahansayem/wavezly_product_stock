import 'package:wavezly/models/product.dart';

/// Result model for Fast Sale multi-scan session
class FastSaleScanResult {
  /// Map of product ID to quantity
  final Map<String, FastSaleScanItem> items;

  FastSaleScanResult({required this.items});

  /// Create empty result
  FastSaleScanResult.empty() : items = {};

  /// Check if result has items
  bool get hasItems => items.isNotEmpty;

  /// Get total item count
  int get totalItems => items.values.fold(0, (sum, item) => sum + item.quantity);
}

/// Individual scanned item in Fast Sale session
class FastSaleScanItem {
  final Product product;
  int quantity;

  FastSaleScanItem({
    required this.product,
    this.quantity = 1,
  });

  /// Increment quantity
  void increment() {
    quantity++;
  }

  /// Decrement quantity (minimum 1)
  void decrement() {
    if (quantity > 1) {
      quantity--;
    }
  }

  /// Get subtotal for this item (uses sale price with cost fallback)
  double get subtotal {
    final price = product.salePrice ?? product.cost ?? 0.0;
    return price * quantity;
  }
}
