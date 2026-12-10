import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/features/inventory/screens/update_product_quantity_screen.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/product.dart';
import 'package:wavezly/screens/add_product_screen.dart';
import 'package:wavezly/screens/product_details_screen.dart';
import 'package:wavezly/screens/stock_history_screen.dart';
import 'package:wavezly/services/product_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/widgets/hk/hk.dart';

enum _StockFilter { all, low, out, category }

/// Product is at or below its own low-stock threshold (but not out of stock).
bool isLowStock(Product p) {
  final qty = p.quantity ?? 0;
  final min = p.minStockLevel;
  return qty > 0 && p.stockAlertEnabled == true && min != null && qty <= min;
}

bool isOutOfStock(Product p) => (p.quantity ?? 0) <= 0;

/// Value of a product's stock at buy price: quantity × cost. The summary's
/// মজুদ মূল্য is the sum of this over the listed rows.
double stockValue(Product p) => (p.quantity ?? 0) * (p.cost ?? 0.0);

class StockBookScreenV2 extends StatefulWidget {
  const StockBookScreenV2({super.key});

  @override
  State<StockBookScreenV2> createState() => _StockBookScreenV2State();
}

class _StockBookScreenV2State extends State<StockBookScreenV2> {
  final TextEditingController _searchController = TextEditingController();
  final ProductService _productService = ProductService();
  late final Stream<List<Product>> _products = _productService.getAllProducts();
  String _searchQuery = '';
  _StockFilter _filter = _StockFilter.all;
  String? _selectedCategory;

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
    setState(() => _searchQuery = _searchController.text);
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

  Future<void> _openFilterSheet(List<Product> products) async {
    final strings = AppStrings.of(context);
    final picked = await showModalBottomSheet<_StockFilter>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        Widget option(_StockFilter f, String label, {String? subtitle}) {
          final selected = f == _filter;
          return ListTile(
            minTileHeight: HkSize.minTap,
            title: Text(label, style: HkText.body),
            subtitle: subtitle == null
                ? null
                : Text(subtitle,
                    style:
                        HkText.body.copyWith(color: AppTheme.textSecondary),),
            trailing: Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? ColorPalette.primary : AppTheme.textSecondary,
            ),
            onTap: () => Navigator.pop(ctx, f),
          );
        }

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(strings.hkFilter,
                    style: HkText.title.copyWith(fontSize: 16),),
              ),
              option(_StockFilter.all, strings.stockFilterAll),
              option(_StockFilter.low, strings.stockFilterLow),
              option(_StockFilter.out, strings.stockFilterOut),
              option(
                _StockFilter.category,
                strings.stockFilterCategory,
                subtitle: _filter == _StockFilter.category
                    ? _selectedCategory
                    : null,
              ),
            ],
          ),
        );
      },
    );
    if (picked == null || !mounted) return;
    if (picked == _StockFilter.category) {
      await _pickCategory(products);
    } else {
      setState(() {
        _filter = picked;
        _selectedCategory = null;
      });
    }
  }

  Future<void> _pickCategory(List<Product> products) async {
    final strings = AppStrings.of(context);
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
                  strings.stockNoCategory,
                  textAlign: TextAlign.center,
                  style: HkText.body.copyWith(color: AppTheme.textSecondary),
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
                            minTileHeight: HkSize.minTap,
                            title: Text(c, style: HkText.body),
                            trailing: c == _selectedCategory
                                ? const Icon(Icons.check,
                                    color: ColorPalette.primary,)
                                : null,
                            onTap: () => Navigator.pop(ctx, c),
                          ),)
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

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      backgroundColor: ColorPalette.canvas,
      appBar: HkAppBar(
        title: strings.stockTitle,
        actions: [
          _HistoryChip(
            label: strings.stockHistoryTitle,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const StockHistoryScreen()),
            ),
          ),
          HkIconButton(
            icon: Icons.more_vert,
            color: ColorPalette.primary,
            tooltip: strings.hkMore,
            onPressed: () {},
          ),
        ],
      ),
      bottomNavigationBar: HkBottomActionBar(
        children: [
          HkOutlinedButton(
            label: strings.stockUpdateQty,
            textStyle: HkText.body,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const UpdateProductQuantityScreen(),
              ),
            ),
          ),
          HkPrimaryButton(
            label: strings.addProduct,
            textStyle: HkText.body,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AddProductScreen()),
            ),
          ),
        ],
      ),
      body: StreamBuilder<List<Product>>(
        stream: _products,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: ColorPalette.primary),
            );
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  strings.stockLoadError('${snapshot.error}'),
                  textAlign: TextAlign.center,
                  style: HkText.body.copyWith(color: ColorPalette.danger),
                ),
              ),
            );
          }

          final allProducts = snapshot.data ?? [];
          final products = _applyFilters(allProducts);
          final totalQty =
              products.fold<int>(0, (sum, p) => sum + (p.quantity ?? 0));
          final totalValue =
              products.fold<double>(0, (sum, p) => sum + stockValue(p));

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              HkSpace.screenMargin,
              HkSpace.screenMargin,
              HkSpace.screenMargin,
              HkSpace.screenMargin,
            ),
            children: [
              _StockSummaryPanel(
                qtyLabel: strings.stockTotalQty,
                qty: NumberFormatter.formatIntToBengali(totalQty),
                valueLabel: strings.stockTotalValue,
                value: formatTaka(totalValue),
              ),
              const SizedBox(height: 16),
              HkSearchField(
                hint: strings.stockSearchHint,
                controller: _searchController,
                onFilter: () => _openFilterSheet(allProducts),
                filterActive: _filter != _StockFilter.all,
              ),
              const SizedBox(height: 16),
              if (products.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 48),
                  child: Column(
                    children: [
                      const Icon(Icons.inventory_2_outlined,
                          size: 64, color: AppTheme.textSecondary,),
                      const SizedBox(height: 16),
                      Text(
                        allProducts.isEmpty
                            ? strings.stockNoProducts
                            : strings.stockNoMatch,
                        style: HkText.body
                            .copyWith(color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
              for (final product in products)
                Padding(
                  padding: const EdgeInsets.only(bottom: HkSpace.gap),
                  child: ProductStockTile(product: product),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// White chip with a primary outline on the app bar: ↺ স্টকের ইতিহাস.
/// Drawn 36dp tall inside a 48dp tap area; the whole chip is tappable.
class _HistoryChip extends StatelessWidget {
  const _HistoryChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: HkSize.minTap),
          child: Center(
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: ColorPalette.surface,
                border: Border.all(color: ColorPalette.primary),
                borderRadius: BorderRadius.circular(HkRadius.button),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.history,
                      size: 20, color: ColorPalette.primary,),
                  const SizedBox(width: 6),
                  Text(label,
                      style:
                          HkText.body.copyWith(color: ColorPalette.primary),),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Blue panel with two lighter boxes: number above label, white text.
class _StockSummaryPanel extends StatelessWidget {
  const _StockSummaryPanel({
    required this.qtyLabel,
    required this.qty,
    required this.valueLabel,
    required this.value,
  });

  final String qtyLabel;
  final String qty;
  final String valueLabel;
  final String value;

  @override
  Widget build(BuildContext context) {
    Widget box(String number, String label) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            decoration: BoxDecoration(
              color: ColorPalette.surface.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(HkRadius.card),
            ),
            child: Column(
              children: [
                Text(
                  number,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: HkText.stat.copyWith(
                      color: ColorPalette.surface, fontWeight: FontWeight.w600,),
                ),
                const SizedBox(height: 4),
                Text(label,
                    style: HkText.body.copyWith(color: ColorPalette.surface),),
              ],
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: ColorPalette.primary,
        borderRadius: BorderRadius.circular(HkRadius.card),
        boxShadow: ColorPalette.cardShadow,
      ),
      child: Row(
        children: [
          box(qty, qtyLabel),
          const SizedBox(width: 24),
          box(value, valueLabel),
        ],
      ),
    );
  }
}

/// One product row: image, name (+ red low/out pill), "স্টক সংখ্যা n", and
/// the stock value (quantity × buy price) at the right.
class ProductStockTile extends StatelessWidget {
  const ProductStockTile({super.key, required this.product});

  final Product product;

  void _openDetails(BuildContext context) {
    if (product.id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppStrings.of(context).stockNoDetails),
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
    final strings = AppStrings.of(context);
    final low = isLowStock(product);
    final out = isOutOfStock(product);
    final badgeText = out
        ? strings.stockFilterOut
        : (low ? strings.stockFilterLow : null);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: ColorPalette.surface,
        borderRadius: BorderRadius.circular(HkRadius.card),
        boxShadow: ColorPalette.cardShadow,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => _openDetails(context),
          borderRadius: BorderRadius.circular(HkRadius.card),
          child: Padding(
            padding: const EdgeInsets.all(HkSpace.cardPadding),
            child: Row(
              children: [
                _ProductImage(url: product.image),
                const SizedBox(width: HkSpace.cardPadding),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              product.name ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: HkText.body
                                  .copyWith(fontWeight: FontWeight.w500),
                            ),
                          ),
                          if (badgeText != null) ...[
                            const SizedBox(width: 6),
                            _AlertPill(text: badgeText),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        strings.stockCount(NumberFormatter.formatIntToBengali(
                            product.quantity ?? 0,),),
                        style: HkText.body.copyWith(
                          color: badgeText != null
                              ? ColorPalette.red600
                              : AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: HkSpace.gap),
                Text(
                  formatTaka(stockValue(product)),
                  style: HkText.stat.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AlertPill extends StatelessWidget {
  const _AlertPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: ColorPalette.red100,
        borderRadius: BorderRadius.circular(HkRadius.pill),
      ),
      child: Text(
        text,
        style: HkText.body.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: ColorPalette.red600,
        ),
      ),
    );
  }
}

class _ProductImage extends StatelessWidget {
  const _ProductImage({this.url});

  final String? url;

  static const double size = 48;

  @override
  Widget build(BuildContext context) {
    const fallback = ColoredBox(
      color: ColorPalette.gray100,
      child: Center(
        child: Icon(Icons.inventory_2_outlined,
            size: 24, color: ColorPalette.primary,),
      ),
    );
    final hasUrl = url != null && url!.trim().isNotEmpty;
    return ClipRRect(
      borderRadius: BorderRadius.circular(HkRadius.chip),
      child: SizedBox(
        width: size,
        height: size,
        child: hasUrl
            ? CachedNetworkImage(
                imageUrl: url!,
                fit: BoxFit.cover,
                placeholder: (_, __) => fallback,
                errorWidget: (_, __, ___) => fallback,
              )
            : fallback,
      ),
    );
  }
}
