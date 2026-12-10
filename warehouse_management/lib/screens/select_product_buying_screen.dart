import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/product.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/models/buying_cart_item.dart';
import 'package:wavezly/models/purchase.dart';
import 'package:wavezly/models/customer.dart';
import 'package:wavezly/services/product_service.dart';
import 'package:wavezly/services/purchase_service.dart';
import 'package:wavezly/services/customer_service.dart';
import 'package:wavezly/functions/toast.dart';
import 'package:wavezly/screens/add_product_screen.dart';
import 'package:wavezly/screens/barcode_scanner_screen.dart';
import 'package:wavezly/screens/payment_confirm_screen.dart';

class SelectProductBuyingScreen extends StatefulWidget {
  const SelectProductBuyingScreen({Key? key}) : super(key: key);

  @override
  _SelectProductBuyingScreenState createState() =>
      _SelectProductBuyingScreenState();
}

class _SelectProductBuyingScreenState extends State<SelectProductBuyingScreen> {
  // Services
  final ProductService _productService = ProductService();

  // State
  final Map<String, int> _selectedProductQuantities = {};
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  List<Product>? _filteredProducts;
  String _filterType = 'all'; // all, low_stock, out_of_stock, in_stock
  bool _isPreparing = false;

  static const Color primary = ColorPalette.primary;

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorPalette.canvas,
      appBar: _buildHeaderBar(),
      body: Column(
        children: [
          _buildSearchBar(),
          Expanded(child: _buildProductList()),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  // =======================================================================
  // HEADER BAR
  // =======================================================================
  PreferredSizeWidget _buildHeaderBar() {
    final strings = AppStrings.of(context);
    return HkAppBar(
      title: strings.buyTitle,
      actions: [
        HkIconButton(
          icon: Icons.help_outline,
          filled: true,
          tooltip: strings.hkHelp,
          onPressed: () => showTextToast('Help feature coming soon'),
        ),
        HkIconButton(
          icon: Icons.more_vert,
          filled: true,
          tooltip: strings.hkMore,
          onPressed: () => showTextToast('More options coming soon'),
        ),
      ],
    );
  }

  // =======================================================================
  // SEARCH (inline filter + barcode)
  // =======================================================================
  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        HkSpace.screenMargin,
        HkSpace.gap,
        HkSpace.screenMargin,
        HkSpace.gap,
      ),
      child: HkSearchField(
        controller: _searchController,
        hint: AppStrings.of(context).sellSearchProduct,
        onChanged: _onSearchChanged,
        onFilter: _showFilterDialog,
        filterActive: _filterType != 'all',
        onBarcode: _handleQrScan,
      ),
    );
  }

  // =======================================================================
  // PRODUCT LIST
  // =======================================================================
  Widget _buildProductList() {
    final strings = AppStrings.of(context);
    return StreamBuilder<List<Product>>(
      stream: _productService.getAllProducts(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: primary),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 48,
                  color: AppTheme.textSecondary,
                ),
                const SizedBox(height: 16),
                Text(
                  strings.buyLoadError,
                  style: HkText.body.copyWith(color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => setState(() {}),
                  child: Text(
                    strings.buyRetry,
                    style: const TextStyle(color: primary),
                  ),
                ),
              ],
            ),
          );
        }

        final products = _applyFilter(_filteredProducts ?? snapshot.data ?? []);

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(
            HkSpace.screenMargin,
            0,
            HkSpace.screenMargin,
            HkSpace.screenMargin * 2,
          ),
          // Products, then the add-product button (or the empty message
          // followed by the button).
          itemCount: products.isEmpty ? 2 : products.length + 1,
          itemBuilder: (context, index) {
            if (products.isEmpty && index == 0) {
              return _buildEmptyMessage(strings);
            }
            if (index >= products.length) return _buildAddProductButton();
            return _buildProductCard(products[index]);
          },
        );
      },
    );
  }

  Widget _buildEmptyMessage(AppStrings strings) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          const Icon(
            Icons.inventory_2_outlined,
            size: 48,
            color: AppTheme.textSecondary,
          ),
          const SizedBox(height: 12),
          Text(
            strings.buyNoProducts,
            style: HkText.body.copyWith(color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildAddProductButton() {
    return Padding(
      padding: const EdgeInsets.only(top: HkSpace.gap),
      child: HkOutlinedButton(
        label: AppStrings.of(context).addProduct,
        trailingIcon: Icons.chevron_right,
        onPressed: _openAddProduct,
      ),
    );
  }

  Future<void> _openAddProduct() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddProductScreen()),
    );
    // The product stream refreshes the list; re-run a search if one is set.
    if (mounted && _searchController.text.isNotEmpty) {
      _onSearchChanged(_searchController.text);
    }
  }

  // =======================================================================
  // PRODUCT CARD
  // =======================================================================
  Widget _buildProductCard(Product product) {
    final strings = AppStrings.of(context);
    final selectedQty = _selectedProductQuantities[product.id] ?? 0;
    final isSelected = selectedQty > 0;
    final quantity = product.quantity ?? 0;
    final labelStyle = HkText.body.copyWith(color: AppTheme.textSecondary);
    final valueStyle = HkText.stat;

    return Container(
      margin: const EdgeInsets.only(bottom: HkSpace.gap),
      decoration: BoxDecoration(
        color: ColorPalette.surface,
        borderRadius: BorderRadius.circular(HkRadius.card),
        border: Border.all(
          color: isSelected ? primary : Colors.transparent,
          width: 2,
        ),
        boxShadow: ColorPalette.cardShadow,
      ),
      child: Stack(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(HkRadius.card),
              onTap: () => _incrementProductQuantity(product),
              onLongPress: () => _decrementProductQuantity(product),
              child: Padding(
                padding: const EdgeInsets.all(HkSpace.cardPadding),
                child: Row(
                  children: [
                    SizedBox(
                      width: 44,
                      height: 44,
                      child: _buildProductAvatar(product),
                    ),
                    const SizedBox(width: HkSpace.cardPadding),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            // Keep the name clear of the selection badge.
                            padding:
                                EdgeInsets.only(right: isSelected ? 48 : 0),
                            child: Text(
                              product.name ?? '',
                              style: valueStyle.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildStatColumn(
                                strings.sellStockCount,
                                NumberFormatter.formatIntToBengali(quantity),
                                labelStyle,
                                quantity < 0
                                    ? valueStyle.copyWith(
                                        color: ColorPalette.danger,
                                      )
                                    : valueStyle,
                              ),
                              _buildStatColumn(
                                strings.sellSalePrice,
                                formatTaka(product.salePrice ?? 0),
                                labelStyle,
                                valueStyle,
                              ),
                              _buildStatColumn(
                                strings.buyCostPrice,
                                formatTaka(product.cost ?? 0),
                                labelStyle,
                                valueStyle,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (isSelected)
            Positioned(
              top: 6,
              right: 6,
              child: _buildSelectionBadge(strings, selectedQty),
            ),
        ],
      ),
    );
  }

  /// Primary check badge; shows "×n" when more than one unit is selected.
  Widget _buildSelectionBadge(AppStrings strings, int qty) {
    final count = NumberFormatter.formatIntToBengali(qty);
    return Semantics(
      label: strings.buySelectedBadge(count),
      excludeSemantics: true,
      child: Container(
        height: 22,
        constraints: const BoxConstraints(minWidth: 22),
        padding: EdgeInsets.symmetric(horizontal: qty > 1 ? 6 : 0),
        decoration: BoxDecoration(
          color: primary,
          borderRadius: BorderRadius.circular(HkRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.check, size: 16, color: ColorPalette.surface),
            if (qty > 1) ...[
              const SizedBox(width: 2),
              Text(
                '×$count',
                style: HkText.button.copyWith(
                  fontSize: 12,
                  color: ColorPalette.surface,
                  height: 1,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatColumn(
    String label,
    String value,
    TextStyle labelStyle,
    TextStyle valueStyle,
  ) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: labelStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: valueStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  /// Round 44dp product picture; falls back to a tinted circle with the
  /// product icon when there is no picture or it fails to load.
  Widget _buildProductAvatar(Product product) {
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.1),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Icon(_getProductIcon(product.group), color: primary, size: 22),
      ),
    );
    final image = product.image;
    if (image == null || image.isEmpty) return fallback;
    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: image,
        width: 44,
        height: 44,
        fit: BoxFit.cover,
        placeholder: (_, __) => fallback,
        errorWidget: (_, __, ___) => fallback,
      ),
    );
  }

  // =======================================================================
  // BOTTOM BAR (flat, full width)
  // =======================================================================
  Widget _buildBottomBar() {
    final strings = AppStrings.of(context);
    final count = NumberFormatter.formatIntToBengali(
      _selectedProductQuantities.length,
    );
    final enabled = !_isPreparing;
    final textStyle = HkText.stat.copyWith(color: ColorPalette.surface);

    return ColoredBox(
      color: primary,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: HkSpace.cardPadding,
            vertical: HkSpace.gap,
          ),
          child: Row(
            children: [
              const Icon(
                Icons.shopping_bag_outlined,
                size: 26,
                color: ColorPalette.surface,
              ),
              const SizedBox(width: HkSpace.gap),
              Expanded(
                child: Text(
                  strings.buySelectedCount(count),
                  style: textStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: HkSpace.gap),
              Semantics(
                button: true,
                enabled: enabled,
                label: strings.buyProducts,
                excludeSemantics: true,
                child: Material(
                  color: ColorPalette.surface,
                  borderRadius: BorderRadius.circular(HkRadius.button),
                  child: InkWell(
                    onTap: enabled ? _onBuyTap : null,
                    borderRadius: BorderRadius.circular(HkRadius.button),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: HkSize.button,
                        minWidth: 96,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: _isPreparing
                            ? const Center(
                                widthFactor: 1,
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: primary,
                                  ),
                                ),
                              )
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    strings.buyProducts,
                                    style: HkText.button.copyWith(
                                      fontSize: 16,
                                      color: primary,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  const Icon(
                                    Icons.chevron_right,
                                    size: 22,
                                    color: primary,
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _onBuyTap() async {
    setState(() => _isPreparing = true);
    try {
      await _handleBuyPressed();
    } finally {
      if (mounted) setState(() => _isPreparing = false);
    }
  }

  // =======================================================================
  // HELPER FUNCTIONS
  // =======================================================================

  IconData _getProductIcon(String? group) {
    switch (group?.toLowerCase()) {
      case 'furniture':
        return Icons.table_restaurant;
      case 'electronics':
        return Icons.lightbulb_outline;
      case 'storage':
        return Icons.inventory_2;
      case 'office':
        return Icons.desk;
      default:
        return Icons.inventory_2;
    }
  }

  List<Product> _applyFilter(List<Product> products) {
    switch (_filterType) {
      case 'low_stock':
        return products.where((p) => (p.quantity ?? 0) < 10).toList();
      case 'out_of_stock':
        return products.where((p) => (p.quantity ?? 0) == 0).toList();
      case 'in_stock':
        return products.where((p) => (p.quantity ?? 0) > 0).toList();
      default:
        return products;
    }
  }

  // =======================================================================
  // EVENT HANDLERS
  // =======================================================================

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      if (query.isNotEmpty) {
        final results = await _productService.searchProducts(query);
        setState(() => _filteredProducts = results);
      } else {
        setState(() => _filteredProducts = null);
      }
    });
  }

  void _incrementProductQuantity(Product product) {
    if (product.id == null) return;

    final currentQty = _selectedProductQuantities[product.id] ?? 0;

    // Safety cap to prevent accidental runaway taps
    if (currentQty >= 9999) {
      showTextToast('সর্বোচ্চ পরিমাণে পৌঁছেছে (9999 টি)');
      return;
    }

    setState(() {
      _selectedProductQuantities[product.id!] = currentQty + 1;
    });
  }

  void _decrementProductQuantity(Product product) {
    if (product.id == null) return;

    final currentQty = _selectedProductQuantities[product.id] ?? 0;

    if (currentQty <= 1) {
      setState(() {
        _selectedProductQuantities.remove(product.id);
      });
    } else {
      setState(() {
        _selectedProductQuantities[product.id!] = currentQty - 1;
      });
    }
  }

  void _showFilterDialog() {
    final strings = AppStrings.of(context);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.buyFilterTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildFilterOption(strings.buyFilterAll, 'all'),
            _buildFilterOption(strings.buyFilterLow, 'low_stock'),
            _buildFilterOption(strings.buyFilterOut, 'out_of_stock'),
            _buildFilterOption(strings.buyFilterIn, 'in_stock'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(strings.buyClose),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterOption(String label, String value) {
    final isSelected = _filterType == value;
    return ListTile(
      leading: Icon(
        isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        color: primary,
      ),
      title: Text(label),
      onTap: () {
        setState(() => _filterType = value);
        Navigator.pop(context);
      },
    );
  }

  Future<void> _handleQrScan() async {
    final product = await Navigator.push<Product>(
      context,
      MaterialPageRoute(
        builder: (_) => const BarcodeScannerScreen(),
      ),
    );

    if (product != null && product.id != null) {
      final currentQty = _selectedProductQuantities[product.id] ?? 0;

      // Safety cap to prevent accidental runaway scans
      if (currentQty >= 9999) {
        showTextToast('${product.name} - সর্বোচ্চ পরিমাণে পৌঁছেছে (9999 টি)');
        return;
      }

      setState(() {
        _selectedProductQuantities[product.id!] = currentQty + 1;
      });
      showTextToast('${product.name} যোগ করা হয়েছে! (${currentQty + 1} টি)');
    }
  }

  Future<void> _handleBuyPressed() async {
    if (_selectedProductQuantities.isEmpty) {
      showTextToast('অনুগ্রহ করে পণ্য নির্বাচন করুন');
      return;
    }

    final cartItems = await _prepareCartItems();
    if (cartItems.isEmpty) {
      showTextToast('পণ্যের তথ্য লোড করা যায়নি');
      return;
    }

    final totalAmount =
        cartItems.fold<double>(0.0, (sum, item) => sum + item.totalCost);
    final suppliers = await _fetchSuppliers();

    if (!mounted) return;

    final result = await Navigator.push<PaymentConfirmResult>(
      context,
      MaterialPageRoute(
        builder: (_) => PaymentConfirmScreen(
          totalPayable: totalAmount,
          cartItems: cartItems,
          suppliers: suppliers,
        ),
      ),
    );

    if (result != null && mounted) {
      await _processPurchaseTransaction(cartItems, result, totalAmount);
    }
  }

  Future<List<BuyingCartItem>> _prepareCartItems() async {
    final cartItems = <BuyingCartItem>[];

    try {
      for (final entry in _selectedProductQuantities.entries) {
        final productId = entry.key;
        final quantity = entry.value;

        final product = await _productService.getProductById(productId);
        if (product != null && product.id != null) {
          cartItems.add(BuyingCartItem(
            productId: product.id!,
            productName: product.name ?? 'Unknown',
            costPrice: product.cost ?? 0.0,
            quantity: quantity,
          ));
        }
      }
    } catch (e) {
      showTextToast('ত্রুটি: পণ্যের তথ্য লোড করা যায়নি');
    }

    return cartItems;
  }

  Future<List<SupplierOption>> _fetchSuppliers() async {
    try {
      final customers = await CustomerService().getCustomers();
      final suppliers = customers
          .where((c) => c.customerType == 'supplier')
          .map((c) => SupplierOption(
                id: c.id ?? '',
                name: c.name ?? '',
                phone: c.phone,
              ))
          .toList();

      suppliers.insert(0, const SupplierOption(id: '', name: 'সরবরাহকারী নেই'));
      return suppliers;
    } catch (e) {
      return [const SupplierOption(id: '', name: 'সরবরাহকারী নেই')];
    }
  }

  Future<void> _processPurchaseTransaction(
    List<BuyingCartItem> cartItems,
    PaymentConfirmResult result,
    double totalAmount,
  ) async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(primary),
          ),
        ),
      );

      final paidAmount =
          result.method == PaymentMethod.due ? 0.0 : result.cashGiven;
      final dueAmount = totalAmount - paidAmount;
      final changeAmount =
          result.cashGiven > totalAmount ? result.cashGiven - totalAmount : 0.0;

      String? supplierName;
      if (result.supplierId != null && result.supplierId!.isNotEmpty) {
        try {
          final customers = await CustomerService().getCustomers();
          final supplier = customers.firstWhere(
            (c) => c.id == result.supplierId,
            orElse: () => Customer(name: null),
          );
          supplierName = supplier.name;
        } catch (e) {
          supplierName = null;
        }
      }

      final purchase = Purchase(
        supplierId:
            result.supplierId?.isEmpty == true ? null : result.supplierId,
        supplierName: supplierName,
        totalAmount: totalAmount,
        paidAmount: paidAmount,
        dueAmount: dueAmount,
        cashGiven: result.cashGiven,
        changeAmount: changeAmount,
        paymentMethod: result.method.databaseValue,
        purchaseDate: result.date,
        receiptImagePath: result.receiptImagePath,
        comment: result.comment,
        smsEnabled: result.smsEnabled,
      );

      await PurchaseService().processPurchase(
        purchase: purchase,
        cartItems: cartItems,
      );

      // Apply local stock increments immediately (server already updated via RPC)
      try {
        final increments = <String, int>{};
        for (final item in cartItems) {
          final productId = item.productId;
          final qty = item.quantity?.toInt() ?? 0;
          if (productId != null && qty > 0) {
            increments[productId] = (increments[productId] ?? 0) + qty;
          }
        }
        if (increments.isNotEmpty) {
          await _productService.applyLocalStockIncrements(
            increments,
            purchaseId: purchase.id,
            purchaseNumber: purchase.purchaseNumber,
          );
          print('✅ Local stock increments applied: $increments');
        }
      } catch (e) {
        // Log warning but don't fail purchase flow
        print('⚠️ Failed to apply local stock increments: $e');
      }

      if (mounted) Navigator.pop(context);

      showTextToast('পণ্য ক্রয় সফল হয়েছে!');

      setState(() {
        _selectedProductQuantities.clear();
        _filteredProducts = null;
      });

      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) Navigator.pop(context);
      showTextToast('ত্রুটি: ${e.toString()}');
    }
  }
}
