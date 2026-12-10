import 'package:flutter/material.dart';
import 'package:wavezly/screens/inventory_screen.dart';
import 'package:wavezly/screens/add_product_screen.dart' show AddProductScreen, AddProductResult;
import 'package:wavezly/screens/product_details_screen.dart'; // Read-only details
import 'package:wavezly/screens/global_search_page.dart';
import 'package:wavezly/services/product_service.dart';
import 'package:wavezly/models/product.dart';

class InventoryScreenWrapper extends StatelessWidget {
  final Function(int) onTabSelected;

  const InventoryScreenWrapper({
    Key? key,
    required this.onTabSelected,
  }) : super(key: key);

  void _handleBack(BuildContext context) {
    // Navigate to home tab (index 0)
    onTabSelected(0);
  }

  void _handleSearch(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const GlobalSearchPage()),
    );
  }

  void _handleMore(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.file_download),
              title: const Text('Export Data'),
              onTap: () {
                Navigator.pop(context);
                // TODO: Implement export functionality
              },
            ),
            ListTile(
              leading: const Icon(Icons.filter_alt),
              title: const Text('Advanced Filters'),
              onTap: () {
                Navigator.pop(context);
                // TODO: Implement advanced filters
              },
            ),
            ListTile(
              leading: const Icon(Icons.settings),
              title: const Text('Settings'),
              onTap: () {
                Navigator.pop(context);
                // Navigate to settings tab
                onTabSelected(3);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _handleAddNewProduct(BuildContext context) async {
    final result = await Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const AddProductScreen()),
    );

    if (result != null && result is AddProductResult) {
      await _handleAddProductResult(context, result);
    }
  }

  Future<void> _handleAddProductResult(BuildContext context, AddProductResult result) async {
    try {
      // Map AddProductResult to Product model
      final product = Product(
        name: result.name,
        cost: result.purchasePrice ?? 0,
        salePrice: result.salePrice,
        wholesalePrice: result.wholesalePrice,
        quantity: result.stockQty,
        group: result.categoryId,
        description: result.details,
        barcode: result.barcode,
        stockAlertEnabled: result.stockAlertEnabled,
        minStockLevel: result.minStockLevel,
        warrantyEnabled: result.warrantyEnabled &&
            (result.warrantyDuration ?? 0) > 0,
        warrantyDuration: result.warrantyDuration,
        warrantyUnit: result.warrantyUnit?.name,
        serialNumber: result.serialNumber,
        sellOnline: result.sellOnline,
      );

      // Persist to database with image file
      final productService = ProductService();
      await productService.addProduct(product, imageFile: result.imageFile);

      // Show success message
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Product added successfully'),
            backgroundColor: Color(0xFF14B8A6),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      // Show error message
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to add product'),
            backgroundColor: Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _handleProductTap(BuildContext context, ProductItem productItem) async {
    // Fetch full product data from ProductService
    final productService = ProductService();
    final fullProduct = await productService.getProductById(productItem.id);

    if (fullProduct == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Product not found')),
      );
      return;
    }

    if (fullProduct.id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid product ID')),
      );
      return;
    }

    // Navigate to ProductDetailsScreen (read-only details)
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ProductDetailsScreen(
          product: fullProduct,
          docID: fullProduct.id!,
        ),
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    return InventoryScreen(
      onBack: () => _handleBack(context),
      onSearch: () => _handleSearch(context),
      onMore: () => _handleMore(context),
      onAddNewProduct: () => _handleAddNewProduct(context),
      onTabSelected: onTabSelected,
      onProductTap: (product) => _handleProductTap(context, product),
    );
  }
}
