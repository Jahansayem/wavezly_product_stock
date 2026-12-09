import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/features/inventory/screens/update_product_quantity_screen.dart';
import 'package:wavezly/screens/add_product_screen.dart';
import 'package:wavezly/screens/product_details_screen.dart';
import 'package:wavezly/screens/stock_history_screen.dart';

import '../models/product.dart';
import '../services/product_service.dart';
import '../utils/color_palette.dart';
import '../utils/number_formatter.dart';

enum _StockFilter { all, low, out, category }

/// Product is at or below its own low-stock threshold (but not out of stock).
bool isLowStock(Product p) {
  final qty = p.quantity ?? 0;
  final min = p.minStockLevel;
  return qty > 0 && p.stockAlertEnabled == true && min != null && qty <= min;
}

bool isOutOfStock(Product p) => (p.quantity ?? 0) <= 0;

class StockBookScreenV2 extends StatefulWidget {
  const StockBookScreenV2({super.key});

  @override
  State<StockBookScreenV2> createState() => _StockBookScreenV2State();
}

class _StockBookScreenV2State extends State<StockBookScreenV2> {
  final TextEditingController _searchController = TextEditingController();
  final ProductService _productService = ProductService();
  String _searchQuery = '';
  _StockFilter _filter = _StockFilter.all;
  String? _selectedCategory;

  // Helper methods
  int _calculateTotalQuantity(List<Product> products) {
    return products.fold<int>(0, (sum, p) => sum + (p.quantity ?? 0));
  }

  double _calculateTotalValue(List<Product> products) {
    return products.fold<double>(
      0,
      (sum, p) => sum + ((p.quantity ?? 0) * (p.cost ?? 0.0))
    );
  }

  String _formatBengaliNumber(double number) {
    return NumberFormatter.formatToBengali(number);
  }

  String _formatPrice(double price) {
    return '${NumberFormatter.formatToBengali(price, decimals: 1)} ৳';
  }

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_updateSearchQuery);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _updateSearchQuery() {
    setState(() {
      _searchQuery = _searchController.text;
    });
  }

  List<Product> _applyFilters(List<Product> products) {
    final query = _searchQuery.trim().toLowerCase();
    return products.where((p) {
      if (query.isNotEmpty) {
        final matches = [p.name, p.barcode, p.group]
            .any((f) => f?.toLowerCase().contains(query) ?? false);
        if (!matches) return false;
      }
      switch (_filter) {
        case _StockFilter.all:
          return true;
        case _StockFilter.low:
          return isLowStock(p);
        case _StockFilter.out:
          return isOutOfStock(p);
        case _StockFilter.category:
          return _selectedCategory == null ||
              (p.group?.trim() ?? '') == _selectedCategory;
      }
    }).toList();
  }

  Future<void> _pickCategory(List<Product> products) async {
    final categories = products
        .map((p) => p.group?.trim() ?? '')
        .where((g) => g.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: categories.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'কোনো ক্যাটাগরি নেই',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.anekBangla(
                    fontSize: 15,
                    color: ColorPalette.slate600,
                  ),
                ),
              )
            : ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.6,
                ),
                child: ListView(
                  shrinkWrap: true,
                  children: categories
                      .map((c) => ListTile(
                            title: Text(c, style: GoogleFonts.anekBangla()),
                            trailing: c == _selectedCategory
                                ? Icon(Icons.check,
                                    color: ColorPalette.tealAccent)
                                : null,
                            onTap: () => Navigator.pop(ctx, c),
                          ))
                      .toList(),
                ),
              ),
      ),
    );

    if (picked != null && mounted) {
      setState(() {
        _filter = _StockFilter.category;
        _selectedCategory = picked;
      });
    }
  }

  Widget _buildFilterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    required Color primaryColor,
    required Color cardColor,
    required Color borderColor,
    required Color textColor,
    IconData? trailingIcon,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label),
            if (trailingIcon != null) ...[
              const SizedBox(width: 2),
              Icon(trailingIcon,
                  size: 16, color: selected ? Colors.white : textColor),
            ],
          ],
        ),
        selected: selected,
        onSelected: (_) => onTap(),
        showCheckmark: false,
        selectedColor: primaryColor,
        backgroundColor: cardColor,
        side: BorderSide(color: selected ? primaryColor : borderColor),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
        labelStyle: GoogleFonts.anekBangla(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: selected ? Colors.white : textColor,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isNarrow = MediaQuery.sizeOf(context).width < 390;
    final primaryColor = ColorPalette.tealAccent;
    final backgroundColor = ColorPalette.gray100;
    final cardColor = ColorPalette.white;
    final textColor = ColorPalette.slate900;
    final mutedColor = ColorPalette.slate600;
    final borderColor = ColorPalette.slate200;

    return Theme(
      data: ThemeData(
        textTheme: GoogleFonts.anekBanglaTextTheme(),
        scaffoldBackgroundColor: backgroundColor,
      ),
      child: Scaffold(
        backgroundColor: backgroundColor,
        body: Stack(
          children: [
            Column(
              children: [
                // App Bar
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        ColorPalette.offerYellowStart,
                        ColorPalette.offerYellowEnd,
                      ],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  padding: EdgeInsets.only(
                    top: 40,
                    left: isNarrow ? 12 : 16,
                    right: isNarrow ? 12 : 16,
                    bottom: 12,
                  ),
                  child: Row(
                    children: [
                      // Back button
                      IconButton(
                        onPressed: () {
                          Navigator.of(context).maybePop();
                        },
                        icon: const Icon(
                          Icons.arrow_back,
                          color: Colors.black87,
                          size: 24,
                        ),
                        padding: const EdgeInsets.all(4),
                        constraints: const BoxConstraints(),
                      ),
                      SizedBox(width: isNarrow ? 8 : 12),
                      // Title (flexible)
                      Expanded(
                        child: Text(
                          'স্টকের হিসাব',
                          style: GoogleFonts.anekBangla(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          softWrap: false,
                        ),
                      ),
                      SizedBox(width: isNarrow ? 4 : 8),
                      // History button (responsive)
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(100),
                        ),
                        padding: EdgeInsets.symmetric(
                          horizontal: isNarrow ? 8 : 12,
                          vertical: 6,
                        ),
                        child: InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const StockHistoryScreen(),
                              ),
                            );
                          },
                          child: isNarrow
                              ? const Icon(
                                  Icons.history,
                                  color: Colors.black87,
                                  size: 16,
                                )
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.history,
                                      color: Colors.black87,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'স্টকের ইতিহাস',
                                      style: GoogleFonts.anekBangla(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.black87,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                      SizedBox(width: isNarrow ? 4 : 8),
                      // More button
                      IconButton(
                        onPressed: () {
                          // TODO: Show more options
                        },
                        icon: const Icon(
                          Icons.more_vert,
                          color: Colors.black87,
                        ),
                        padding: const EdgeInsets.all(4),
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                ),
                // Scrollable content with StreamBuilder
                Expanded(
                  child: StreamBuilder<List<Product>>(
                    stream: _productService.getAllProducts(),
                    builder: (context, snapshot) {
                      // Loading state
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return Center(
                          child: CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                          ),
                        );
                      }

                      // Error state
                      if (snapshot.hasError) {
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
                              const SizedBox(height: 16),
                              Text(
                                'ত্রুটি: ${snapshot.error}',
                                style: GoogleFonts.anekBangla(
                                  fontSize: 16,
                                  color: textColor,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      // Get products and calculate totals
                      final allProducts = snapshot.data ?? [];
                      final filteredProducts = _applyFilters(allProducts);

                      final totalQty = _calculateTotalQuantity(filteredProducts);
                      final totalValue = _calculateTotalValue(filteredProducts);

                      // Build content with dynamic data
                      return ScrollConfiguration(
                        behavior: _NoGlowScrollBehavior(),
                        child: ListView(
                          padding: EdgeInsets.fromLTRB(
                            16,
                            16,
                            16,
                            120 + MediaQuery.paddingOf(context).bottom,
                          ),
                          children: [
                            // Summary cards
                            Row(
                              children: [
                                Expanded(
                                  child: SummaryCard(
                                    label: 'মোট মজুদ',
                                    value: _formatBengaliNumber(totalQty.toDouble()),
                                    primaryColor: primaryColor,
                                    cardColor: cardColor,
                                    mutedColor: mutedColor,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: SummaryCard(
                                    label: 'মজুদ মূল্য',
                                    value: _formatPrice(totalValue),
                                    primaryColor: primaryColor,
                                    cardColor: cardColor,
                                    mutedColor: mutedColor,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            // Search
                            Container(
                              height: 44,
                              decoration: BoxDecoration(
                                color: cardColor,
                                border: Border.all(color: borderColor),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: TextField(
                                controller: _searchController,
                                style: GoogleFonts.anekBangla(
                                  fontSize: 14,
                                  color: textColor,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'পণ্য খোঁজ করুন',
                                  hintStyle: GoogleFonts.anekBangla(
                                    fontSize: 14,
                                    color: mutedColor,
                                  ),
                                  prefixIcon: Icon(
                                    Icons.search,
                                    color: mutedColor,
                                    size: 20,
                                  ),
                                  suffixIcon: _searchQuery.isEmpty
                                      ? null
                                      : IconButton(
                                          icon: Icon(Icons.close,
                                              color: mutedColor, size: 20),
                                          onPressed: _searchController.clear,
                                        ),
                                  border: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            // Filter chips
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _buildFilterChip(
                                    label: 'সব',
                                    selected: _filter == _StockFilter.all,
                                    onTap: () => setState(() {
                                      _filter = _StockFilter.all;
                                      _selectedCategory = null;
                                    }),
                                    primaryColor: primaryColor,
                                    cardColor: cardColor,
                                    borderColor: borderColor,
                                    textColor: textColor,
                                  ),
                                  _buildFilterChip(
                                    label: 'কম স্টক',
                                    selected: _filter == _StockFilter.low,
                                    onTap: () => setState(() {
                                      _filter = _StockFilter.low;
                                      _selectedCategory = null;
                                    }),
                                    primaryColor: primaryColor,
                                    cardColor: cardColor,
                                    borderColor: borderColor,
                                    textColor: textColor,
                                  ),
                                  _buildFilterChip(
                                    label: 'স্টক শেষ',
                                    selected: _filter == _StockFilter.out,
                                    onTap: () => setState(() {
                                      _filter = _StockFilter.out;
                                      _selectedCategory = null;
                                    }),
                                    primaryColor: primaryColor,
                                    cardColor: cardColor,
                                    borderColor: borderColor,
                                    textColor: textColor,
                                  ),
                                  _buildFilterChip(
                                    label: _filter == _StockFilter.category &&
                                            _selectedCategory != null
                                        ? 'ক্যাটাগরি: $_selectedCategory'
                                        : 'ক্যাটাগরি',
                                    selected:
                                        _filter == _StockFilter.category,
                                    onTap: () => _pickCategory(allProducts),
                                    primaryColor: primaryColor,
                                    cardColor: cardColor,
                                    borderColor: borderColor,
                                    textColor: textColor,
                                    trailingIcon: Icons.arrow_drop_down,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            if (filteredProducts.isEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 48),
                                child: Column(
                                  children: [
                                    Icon(Icons.inventory_2_outlined,
                                        size: 64, color: mutedColor),
                                    const SizedBox(height: 16),
                                    Text(
                                      allProducts.isEmpty
                                          ? 'কোনো পণ্য নেই'
                                          : 'কোনো পণ্য পাওয়া যায়নি',
                                      style: GoogleFonts.anekBangla(
                                        fontSize: 16,
                                        color: mutedColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            // Product list
                            ...filteredProducts.map((product) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: ProductStockTile(
                                    product: product,
                                    primaryColor: primaryColor,
                                    cardColor: cardColor,
                                    textColor: textColor,
                                    mutedColor: mutedColor,
                                    borderColor: borderColor,
                                  ),
                                )),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            // Bottom action bar
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: BottomActionBar(
                primaryColor: primaryColor,
                cardColor: cardColor,
                borderColor: borderColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Helper widget: Summary Card
class SummaryCard extends StatelessWidget {
  final String label;
  final String value;
  final Color primaryColor;
  final Color cardColor;
  final Color mutedColor;

  const SummaryCard({
    super.key,
    required this.label,
    required this.value,
    required this.primaryColor,
    required this.cardColor,
    required this.mutedColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border(
          bottom: BorderSide(
            color: primaryColor,
            width: 4,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Text(
            label,
            style: GoogleFonts.anekBangla(
              fontSize: 12,
              color: mutedColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: GoogleFonts.anekBangla(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: primaryColor,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// Helper widget: Product Stock Tile
class ProductStockTile extends StatelessWidget {
  final Product product;
  final Color primaryColor;
  final Color cardColor;
  final Color textColor;
  final Color mutedColor;
  final Color borderColor;

  const ProductStockTile({
    super.key,
    required this.product,
    required this.primaryColor,
    required this.cardColor,
    required this.textColor,
    required this.mutedColor,
    required this.borderColor,
  });

  void _openDetails(BuildContext context) {
    if (product.id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'পণ্যের বিস্তারিত দেখা যাচ্ছে না',
            style: GoogleFonts.anekBangla(),
          ),
          backgroundColor: ColorPalette.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductDetailsScreen(
          product: product,
          docID: product.id!,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final low = isLowStock(product);
    final out = isOutOfStock(product);
    final alert = low || out;
    const red = ColorPalette.red600;
    final badgeText = out ? 'স্টক শেষ' : (low ? 'কম স্টক' : null);

    return Material(
      color: alert ? ColorPalette.rose50 : cardColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () => _openDetails(context),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: alert
                  ? ColorPalette.bakirReceiveRedBorder
                  : borderColor.withOpacity(0.5),
            ),
          ),
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // Icon container
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: alert
                      ? ColorPalette.red100
                      : borderColor.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  alert ? Icons.warning_amber_rounded : Icons.inventory_2,
                  color: alert ? red : primaryColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              // Title and subtitle
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            product.name ?? 'Unknown',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.anekBangla(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: alert ? red : textColor,
                            ),
                          ),
                        ),
                        if (badgeText != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: ColorPalette.red100,
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              badgeText,
                              style: GoogleFonts.anekBangla(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: red,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'স্টক সংখ্যা ${NumberFormatter.formatIntToBengali(product.quantity ?? 0)}',
                      style: GoogleFonts.anekBangla(
                        fontSize: 12,
                        fontWeight: alert ? FontWeight.w600 : FontWeight.w400,
                        color: alert ? red : mutedColor,
                      ),
                    ),
                  ],
                ),
              ),
              // Price
              Text(
                '${NumberFormatter.formatToBengali(product.cost ?? 0, decimals: 1)} ৳',
                style: GoogleFonts.anekBangla(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: primaryColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Helper widget: Bottom Action Bar
class BottomActionBar extends StatelessWidget {
  final Color primaryColor;
  final Color cardColor;
  final Color borderColor;

  const BottomActionBar({
    super.key,
    required this.primaryColor,
    required this.cardColor,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        border: Border(
          top: BorderSide(color: borderColor),
        ),
      ),
      padding: const EdgeInsets.all(16),
      // Keep the Container (background + border) outside the SafeArea so the
      // card colour extends behind the system navigation bar, while the
      // buttons themselves are lifted above it on edge-to-edge devices.
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            // Update button (outline)
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const UpdateProductQuantityScreen(),
                    ),
                  );
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: primaryColor,
                  side: BorderSide(color: primaryColor, width: 2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                child: Text(
                  'পণ্য সংখ্যা আপডেট করুন',
                  style: GoogleFonts.anekBangla(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            // Add product button (filled)
            Expanded(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AddProductScreen(),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  elevation: 4,
                  shadowColor: primaryColor.withOpacity(0.3),
                ),
                child: Text(
                  'প্রোডাক্ট যুক্ত করুন',
                  style: GoogleFonts.anekBangla(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// No glow scroll behavior
class _NoGlowScrollBehavior extends ScrollBehavior {
  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
