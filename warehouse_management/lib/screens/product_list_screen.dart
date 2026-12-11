import 'package:wavezly/functions/recycle_bin_confirm_dialog.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/features/tour/practice_mode.dart';
import 'package:wavezly/features/tour/tour_controller.dart';
import 'package:wavezly/features/tour/tour_step.dart';
import 'package:wavezly/features/tour/tour_target.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/product.dart';
import '../services/pdf_export_service.dart';
import '../services/product_service.dart';
import '../utils/color_palette.dart';
import '../utils/number_formatter.dart';
import 'product_details_screen.dart'; // Read-only details
import 'edit_product_screen.dart'; // Edit screen
import 'add_product_screen.dart' show AddProductScreen, AddProductResult;
import 'barcode_scanner_screen.dart';

class ProductListScreen extends StatefulWidget {
  const ProductListScreen({Key? key, this.productService}) : super(key: key);

  /// Defaults to a new [ProductService] (tests pass a fake).
  final ProductService? productService;

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  late final ProductService _productService =
      widget.productService ?? ProductService();
  late final PdfExportService _pdfExportService = PdfExportService();
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounceTimer;
  String _searchQuery = '';

  /// Category the list is filtered by (null = all categories).
  String? _categoryFilter;
  List<Product> _products = [];
  List<Product> _filteredProducts = [];

  // Manual stream subscription for instant rendering
  StreamSubscription<List<Product>>? _productsSub;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);

    // Subscribe to local-only stream for instant cache-first loading
    _productsSub = _productService.getAllProductsLocalOnly().listen(
      (products) {
        if (mounted) {
          setState(() {
            _products = products;
            _filterProducts();
          });
        }
      },
      onError: (error) {
        debugPrint('Product stream error: $error');
      },
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounceTimer?.cancel();
    _productsSub?.cancel();
    super.dispose();
  }

  void _onSearchChanged() {
    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();

    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {
        _searchQuery = _searchController.text.trim();
        _filterProducts();
      });
    });
  }

  void _filterProducts() {
    final queryLower = _searchQuery.toLowerCase();
    _filteredProducts = _products.where((product) {
      if (_categoryFilter != null && product.group != _categoryFilter) {
        return false;
      }
      if (queryLower.isEmpty) return true;
      return (product.name ?? '').toLowerCase().contains(queryLower);
    }).toList();
  }

  bool get _isFiltering => _searchQuery.isNotEmpty || _categoryFilter != null;

  Future<void> _exportToPDF() async {
    final strings = AppStrings.of(context);
    try {
      await _pdfExportService.exportProductList(
        products: List<Product>.from(_filteredProducts),
        filterLabel: _searchQuery.isEmpty
            ? strings.productPdfAll
            : strings.productPdfSearch(_searchQuery),
      );
    } on Exception catch (error) {
      _showStatusMessage(error.toString().replaceFirst('Exception: ', ''));
    } catch (error) {
      _showStatusMessage(strings.productPdfFailed, isError: true);
      debugPrint('Product PDF export failed: $error');
    }
  }

  void _showStatusMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message,
            style: HkText.body.copyWith(color: ColorPalette.surface)),
        backgroundColor: isError ? ColorPalette.danger : ColorPalette.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _showCategoryFilter() async {
    final strings = AppStrings.of(context);
    final groups = await _productService
        .getProductGroupsStream()
        .first
        .catchError((_) => <String>[]);
    if (!mounted) return;

    // Sentinel for "all categories" so a null pop (dismiss) changes nothing.
    const all = '\u0000all';
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(HkRadius.card * 2)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.6,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: HkSpace.gap),
            children: [
              Padding(
                padding: const EdgeInsets.all(HkSpace.cardPadding),
                child: Text(strings.productFilterTitle,
                    style: HkText.title.copyWith(fontSize: 16)),
              ),
              _filterOption(sheetContext, strings.productFilterAll, all,
                  _categoryFilter == null),
              for (final g in groups)
                _filterOption(sheetContext, g, g, _categoryFilter == g),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _categoryFilter = picked == all ? null : picked;
      _filterProducts();
    });
  }

  Widget _filterOption(
      BuildContext sheetContext, String label, String value, bool selected) {
    return ListTile(
      title: Text(label, style: HkText.body),
      trailing: selected
          ? const Icon(Icons.check, color: ColorPalette.primary)
          : null,
      onTap: () => Navigator.pop(sheetContext, value),
    );
  }

  void _showProductOptions(BuildContext context, Product product) {
    final strings = AppStrings.of(context);
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(HkRadius.card * 2)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(HkSpace.gap),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.edit, color: ColorPalette.primary),
                title: Text(strings.productEditAction, style: HkText.body),
                onTap: () {
                  Navigator.pop(sheetContext);
                  if (product.id == null) {
                    _showStatusMessage(strings.productCannotEdit,
                        isError: true);
                    return;
                  }
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => EditProductScreen(
                        product: product,
                        docID: product.id!,
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete, color: ColorPalette.danger),
                title: Text(strings.productDeleteAction, style: HkText.body),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  final confirm = await confirmMoveToRecycleBin(
                    context,
                    what: strings.productDeleteWhat,
                  );
                  if (confirm == true && product.id != null) {
                    await _productService.deleteProduct(product.id!);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      backgroundColor: ColorPalette.canvas,
      appBar: _buildHeader(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                HkSpace.screenMargin, HkSpace.gap, HkSpace.screenMargin, 0),
            child: HkSearchField(
              controller: _searchController,
              hint: strings.productSearchHint,
              filterActive: _categoryFilter != null,
              onFilter: _showCategoryFilter,
              onBarcode: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const BarcodeScannerScreen()),
                );
              },
            ),
          ),
          _buildProductCount(),
          Expanded(child: _buildProductList()),
        ],
      ),
      bottomNavigationBar: HkBottomActionBar(
        children: [
          TourTarget(
            id: TourIds.productAdd,
            child: HkPrimaryButton(
              icon: Icons.add,
              label: strings.addProduct,
              onPressed: _openAddProduct,
            ),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildHeader() {
    final strings = AppStrings.of(context);
    return HkAppBar(
      title: strings.productListTitle,
      actions: [
        HkIconButton(
          icon: Icons.picture_as_pdf_outlined,
          filled: true,
          tooltip: strings.hkPdf,
          onPressed: _exportToPDF,
        ),
        HkIconButton(
          icon: Icons.help_outline,
          filled: true,
          tooltip: strings.hkHelp,
          onPressed: () {
            // TODO: Show help
          },
        ),
      ],
    );
  }

  Widget _buildProductCount() {
    final count = _products.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          HkSpace.screenMargin + 8, 16, HkSpace.screenMargin, 8),
      child: Text(
        AppStrings.of(context)
            .totalProductsCount(NumberFormatter.formatIntToBengali(count)),
        style: HkText.body.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _buildEmpty(IconData icon, String title, String hint) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64, color: ColorPalette.gray400),
          const SizedBox(height: 16),
          Text(
            title,
            style: HkText.title.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 8),
          Text(
            hint,
            textAlign: TextAlign.center,
            style: HkText.body.copyWith(color: ColorPalette.gray400),
          ),
        ],
      ),
    );
  }

  Widget _buildProductList() {
    final strings = AppStrings.of(context);
    // Render immediately from local state (no blocking spinner)
    if (_products.isEmpty) {
      return _buildEmpty(Icons.inventory_2_outlined, strings.productEmptyTitle,
          strings.productEmptyHint);
    }

    if (_filteredProducts.isEmpty && _isFiltering) {
      return _buildEmpty(Icons.search_off, strings.productNoMatchTitle,
          strings.productNoMatchHint);
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
          HkSpace.screenMargin, 0, HkSpace.screenMargin, HkSpace.gap),
      itemCount: _filteredProducts.length,
      separatorBuilder: (_, __) => const SizedBox(height: HkSpace.gap),
      itemBuilder: (context, index) {
        final product = _filteredProducts[index];
        return _ProductTile(
          product: product,
          onTap: () {
            if (product.id == null || product.id!.isEmpty) {
              _showStatusMessage(strings.productCannotOpen, isError: true);
              return;
            }
            // Row tap opens read-only details screen
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ProductDetailsScreen(
                  product: product,
                  docID: product.id!,
                ),
              ),
            );
          },
          onMoreTap: () => _showProductOptions(context, product),
        );
      },
    );
  }

  Future<void> _openAddProduct() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddProductScreen()),
    );

    if (result != null && result is AddProductResult) {
      await _handleAddProductResult(result);
    }
  }

  /// [_handleAddProductResult], for tests.
  @visibleForTesting
  Future<void> handleAddResultForTest(AddProductResult result) =>
      _handleAddProductResult(result);

  Future<void> _handleAddProductResult(AddProductResult result) async {
    final strings = AppStrings.of(context);
    // অ্যাপ ট্রেইনিং practice tour: show the result, save nothing.
    if (PracticeMode.isActive) {
      await TourController.instance.practiceCompleted(strings.tourProductDone);
      return;
    }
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
        warrantyEnabled:
            result.warrantyEnabled && (result.warrantyDuration ?? 0) > 0,
        warrantyDuration: result.warrantyDuration,
        warrantyUnit: result.warrantyUnit?.name,
        serialNumber: result.serialNumber,
        sellOnline: result.sellOnline,
      );

      // Persist to database with image file
      await _productService.addProduct(product, imageFile: result.imageFile);

      _showStatusMessage(strings.productAdded);
    } catch (e) {
      _showStatusMessage(strings.productAddFailed, isError: true);
    }
  }
}

/// One product row: white card (radius 8, light shadow), 44dp round image,
/// name 16sp, price always in red, ⋮ with a 48dp tap area.
class _ProductTile extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;
  final VoidCallback onMoreTap;

  const _ProductTile({
    required this.product,
    required this.onTap,
    required this.onMoreTap,
  });

  static const double imageSize = 44;

  @override
  Widget build(BuildContext context) {
    final image = product.image;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(HkRadius.card),
        boxShadow: ColorPalette.cardShadow,
      ),
      child: Material(
        color: ColorPalette.surface,
        borderRadius: BorderRadius.circular(HkRadius.card),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(HkRadius.card),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(HkSpace.cardPadding, 16, 0, 16),
            child: Row(
              children: [
                ClipOval(
                  child: Container(
                    width: imageSize,
                    height: imageSize,
                    color: ColorPalette.gray100,
                    child: image != null && image.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: image,
                            fit: BoxFit.cover,
                            placeholder: (context, url) => const Center(
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: ColorPalette.primary,
                                ),
                              ),
                            ),
                            errorWidget: (context, url, error) => const Icon(
                              Icons.broken_image,
                              size: 22,
                              color: ColorPalette.gray400,
                            ),
                          )
                        : const Icon(
                            Icons.image,
                            size: 22,
                            color: ColorPalette.gray400,
                          ),
                  ),
                ),
                const SizedBox(width: HkSpace.cardPadding),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            HkText.stat.copyWith(fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatTaka(product.salePrice ?? product.cost ?? 0),
                        style: HkText.body.copyWith(color: ColorPalette.danger),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  constraints: const BoxConstraints(
                    minWidth: HkSize.minTap,
                    minHeight: HkSize.minTap,
                  ),
                  icon:
                      const Icon(Icons.more_vert, color: AppTheme.textPrimary),
                  onPressed: onMoreTap,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
