import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/features/tour/tour_step.dart';
import 'package:wavezly/features/tour/tour_target.dart';
import 'package:wavezly/functions/oversell_dialog.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/models/buying_cart_item.dart';
import 'package:wavezly/models/selling_cart_item.dart';
import 'package:wavezly/models/product.dart';
import 'package:wavezly/screens/selling_checkout_screen.dart';
import 'package:wavezly/screens/barcode_scanner_screen.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/widgets/purchase_cart_item_card.dart';

/// Result returned from PurchaseCartScreen containing checkout data
class PurchaseCartCheckoutResult {
  final SellingCheckoutResult checkout;
  final List<SellingCartItem> items;
  final double totalAmount;

  const PurchaseCartCheckoutResult({
    required this.checkout,
    required this.items,
    required this.totalAmount,
  });
}

class PurchaseCartScreen extends StatefulWidget {
  final List<BuyingCartItem>? initialItems;

  /// Stock on hand per product id. When given (sale flow), checkout warns
  /// before selling more than the stock.
  final Map<String, int>? stockByProductId;

  const PurchaseCartScreen({
    Key? key,
    this.initialItems,
    this.stockByProductId,
  }) : super(key: key);

  @override
  State<PurchaseCartScreen> createState() => _PurchaseCartScreenState();
}

class _PurchaseCartScreenState extends State<PurchaseCartScreen> {
  // Form controllers
  final TextEditingController _batchController = TextEditingController();
  final TextEditingController _invoiceController = TextEditingController();
  final TextEditingController _discountController = TextEditingController();
  final TextEditingController _deliveryController = TextEditingController();

  // Cart data
  late List<BuyingCartItem> _cartItems;

  // Per-item controllers (Map keyed by productId)
  final Map<String, _ItemControllers> _itemControllers = {};

  // Toggles
  bool _discountEnabled = false;
  String _discountUnit = 'taka'; // 'taka' or 'percent'
  bool _deliveryEnabled = false;

  // Calculated values
  double _subtotal = 0.0;
  double _discountAmount = 0.0;
  double _deliveryAmount = 0.0;
  double _grandTotal = 0.0;

  @override
  void initState() {
    super.initState();

    // Initialize cart items from constructor
    _cartItems = widget.initialItems ?? [];

    // Create controllers for each item
    for (var item in _cartItems) {
      _itemControllers[item.productId] = _ItemControllers(
        qtyController: TextEditingController(text: item.quantity.toString()),
        priceController: TextEditingController(text: item.costPrice.toString()),
      );

      // Add listeners for live calculation
      _itemControllers[item.productId]!.qtyController.addListener(_recalculateTotals);
      _itemControllers[item.productId]!.priceController.addListener(_recalculateTotals);
    }

    // Form input listeners
    _discountController.addListener(_recalculateTotals);
    _deliveryController.addListener(_recalculateTotals);

    // Initial calculation
    _recalculateTotals();
  }

  @override
  void dispose() {
    _batchController.dispose();
    _invoiceController.dispose();
    _discountController.dispose();
    _deliveryController.dispose();

    // Dispose all item controllers
    for (var controllers in _itemControllers.values) {
      controllers.dispose();
    }

    super.dispose();
  }

  void _recalculateTotals() {
    setState(() {
      // Subtotal from all items
      _subtotal = 0.0;
      for (int i = 0; i < _cartItems.length; i++) {
        final item = _cartItems[i];
        final controllers = _itemControllers[item.productId];
        if (controllers != null) {
          final qty = double.tryParse(controllers.qtyController.text) ?? 0.0;
          final price = double.tryParse(controllers.priceController.text) ?? 0.0;
          _subtotal += (qty * price);
        }
      }

      // Discount calculation
      if (_discountEnabled) {
        double discountValue = double.tryParse(_discountController.text) ?? 0.0;
        if (_discountUnit == 'percent') {
          _discountAmount = (_subtotal * discountValue / 100);
        } else {
          _discountAmount = discountValue;
        }
        _discountAmount = _discountAmount.clamp(0.0, _subtotal);
      } else {
        _discountAmount = 0.0;
      }

      // Delivery
      _deliveryAmount = _deliveryEnabled
          ? (double.tryParse(_deliveryController.text) ?? 0.0)
          : 0.0;

      // Grand total
      _grandTotal = _subtotal - _discountAmount + _deliveryAmount;
    });
  }

  void _updateItemExpiry(String productId, DateTime expiryDate) {
    setState(() {
      final index = _cartItems.indexWhere((item) => item.productId == productId);
      if (index != -1) {
        _cartItems[index] = _cartItems[index].copyWith(expiryDate: expiryDate);
      }
    });
  }

  void _updateItemFromProduct(String productId, Product product) {
    setState(() {
      final index = _cartItems.indexWhere((item) => item.productId == productId);
      if (index != -1) {
        _cartItems[index] = _cartItems[index].copyWith(
          productName: product.name,
          costPrice: product.cost ?? _cartItems[index].costPrice,
          imageUrl: product.image,
        );
        // Update controller
        _itemControllers[productId]?.priceController.text =
            (product.cost ?? _cartItems[index].costPrice).toString();
      }
      _recalculateTotals();
    });
  }

  void _removeItem(String productId) {
    setState(() {
      _cartItems.removeWhere((item) => item.productId == productId);
      _itemControllers[productId]?.dispose();
      _itemControllers.remove(productId);
      _recalculateTotals();
    });
  }

  Future<void> _navigateToCheckout() async {
    if (_cartItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('কার্টে কোনো পণ্য নেই', style: GoogleFonts.notoSansBengali()),
          backgroundColor: ColorPalette.mandy,
        ),
      );
      return;
    }

    // Convert BuyingCartItem to SellingCartItem for checkout
    final sellingItems = _cartItems.map((item) {
      final controllers = _itemControllers[item.productId];
      final qty = int.tryParse(controllers?.qtyController.text ?? '0') ?? 0;
      final price = double.tryParse(controllers?.priceController.text ?? '0') ?? 0.0;

      return SellingCartItem(
        productId: item.productId,
        productName: item.productName,
        salePrice: price,
        quantity: qty,
        stockAvailable: widget.stockByProductId?[item.productId] ?? 999,
        imageUrl: item.imageUrl,
      );
    }).toList();

    // Warn (but allow) when a quantity is more than the stock on hand.
    final stockMap = widget.stockByProductId;
    if (stockMap != null) {
      final oversold = <OversellLine>[
        for (final item in sellingItems)
          if (stockMap.containsKey(item.productId) &&
              item.quantity > stockMap[item.productId]!)
            OversellLine(
              productName: item.productName,
              stock: stockMap[item.productId]!,
              quantity: item.quantity,
            ),
      ];
      if (oversold.isNotEmpty) {
        final proceed = await confirmOversell(context, oversold);
        if (!proceed || !mounted) return;
      }
    }

    // Navigate to checkout screen and await result
    final checkoutResult = await Navigator.push<SellingCheckoutResult>(
      context,
      MaterialPageRoute(
        builder: (context) => SellingCheckoutScreen(
          cartItems: sellingItems,
          totalAmount: _grandTotal,
        ),
      ),
    );

    // If user cancelled checkout, stay on cart screen
    if (checkoutResult == null) return;

    // Return combined result to caller (SalesScreen)
    if (mounted) {
      Navigator.pop(
        context,
        PurchaseCartCheckoutResult(
          checkout: checkoutResult,
          items: sellingItems,
          totalAmount: _grandTotal,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;
    final isKeyboardOpen = keyboardHeight > 0;

    return Theme(
      data: Theme.of(context).copyWith(
        textTheme: GoogleFonts.notoSansBengaliTextTheme(
          Theme.of(context).textTheme,
        ),
      ),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        appBar: const HkAppBar(title: 'কার্ট'),
        body: Column(
          children: [
            // Top form section
            _buildTopFormSection(),
            // Table header
            _buildTableHeader(),
            // Scrollable content
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    // Cart items list
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 16),
                      itemCount: _cartItems.length,
                      itemBuilder: (context, index) {
                        final item = _cartItems[index];
                        final controllers = _itemControllers[item.productId];

                        if (controllers == null) return const SizedBox.shrink();

                        return PurchaseCartItemCard(
                          item: item,
                          qtyTourId: index == 0 ? TourIds.sellQuantity : null,
                          qtyController: controllers.qtyController,
                          priceController: controllers.priceController,
                          onBarcodePressed: () async {
                            final product = await Navigator.push<Product>(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const BarcodeScannerScreen(),
                              ),
                            );
                            if (product != null) {
                              _updateItemFromProduct(item.productId, product);
                            }
                          },
                          onExpiryPressed: () async {
                            final date = await showDatePicker(
                              context: context,
                              initialDate: item.expiryDate ?? DateTime.now().add(const Duration(days: 365)),
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(const Duration(days: 3650)),
                            );
                            if (date != null) {
                              _updateItemExpiry(item.productId, date);
                            }
                          },
                          onEditPressed: () {
                            _showEditDialog(item, controllers);
                          },
                          onRemove: () {
                            _removeItem(item.productId);
                          },
                        );
                      },
                    ),
                    // Subtotal row
                    _buildSubtotalRow(),
                    // Discount section
                    _buildDiscountSection(),
                    // Delivery section
                    _buildDeliverySection(),
                    // Space for keyboard when open
                    if (isKeyboardOpen) SizedBox(height: keyboardHeight),
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: isKeyboardOpen ? null : _buildBottomCheckoutBar(),
      ),
    );
  }

  Widget _buildTopFormSection() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: HkSpace.screenMargin, vertical: 10),
      color: Colors.white,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ব্যাচ',
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                TextField(
                  controller: _batchController,
                  decoration: InputDecoration(
                    hintText: 'ব্যাচ',
                    hintStyle: GoogleFonts.notoSansBengali(color: Colors.grey, fontSize: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: ColorPalette.slate200),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: ColorPalette.slate200),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: ColorPalette.tealAccent, width: 2),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    isDense: true,
                  ),
                  style: GoogleFonts.notoSansBengali(fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'চালান নং',
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                TextField(
                  controller: _invoiceController,
                  decoration: InputDecoration(
                    hintText: 'চালান নং',
                    hintStyle: GoogleFonts.notoSansBengali(color: Colors.grey, fontSize: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: ColorPalette.slate200),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: ColorPalette.slate200),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: ColorPalette.tealAccent, width: 2),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    isDense: true,
                  ),
                  style: GoogleFonts.notoSansBengali(fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: HkSpace.screenMargin, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        border: Border(
          bottom: BorderSide(color: ColorPalette.slate200),
        ),
      ),
      child: Row(
        children: [
          // Product column - fixed width to match card layout
          SizedBox(
            width: 80,
            child: Text(
              'পণ্য',
              style: GoogleFonts.notoSansBengali(
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(width: 12),
          // Quantity, Price, Total columns - equal width
          Expanded(
            child: Text(
              'পরিমান',
              style: GoogleFonts.notoSansBengali(
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'দর',
              style: GoogleFonts.notoSansBengali(
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'মোট',
              style: GoogleFonts.notoSansBengali(
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubtotalRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: ColorPalette.slate200),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'মোট',
            style: GoogleFonts.notoSansBengali(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            formatTaka(_subtotal),
            style: GoogleFonts.notoSansBengali(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDiscountSection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'ডিসকাউন্ট',
                style: GoogleFonts.notoSansBengali(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Switch(
                value: _discountEnabled,
                onChanged: (value) {
                  setState(() {
                    _discountEnabled = value;
                    if (!value) {
                      _discountController.clear();
                    }
                    _recalculateTotals();
                  });
                },
                activeColor: ColorPalette.tealAccent,
              ),
            ],
          ),
          if (_discountEnabled) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  'ডিসকাউন্ট',
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 12,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _discountController,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.right,
                    decoration: InputDecoration(
                      hintText: 'ডিসকাউন্ট',
                      hintStyle: GoogleFonts.notoSansBengali(color: Colors.grey),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: ColorPalette.slate200),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: ColorPalette.slate200),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: ColorPalette.tealAccent, width: 2),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  decoration: BoxDecoration(
                    color: ColorPalette.tealAccent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: DropdownButton<String>(
                    value: _discountUnit,
                    underline: const SizedBox(),
                    dropdownColor: ColorPalette.tealAccent,
                    style: GoogleFonts.notoSansBengali(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                    icon: const Icon(Icons.arrow_drop_down, color: Colors.white),
                    items: [
                      DropdownMenuItem(
                        value: 'taka',
                        child: Text('৳', style: GoogleFonts.notoSansBengali(color: Colors.white)),
                      ),
                      DropdownMenuItem(
                        value: 'percent',
                        child: Text('%', style: GoogleFonts.notoSansBengali(color: Colors.white)),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          _discountUnit = value;
                          _recalculateTotals();
                        });
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDeliverySection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'ডেলিভারী চার্জ',
                style: GoogleFonts.notoSansBengali(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Switch(
                value: _deliveryEnabled,
                onChanged: (value) {
                  setState(() {
                    _deliveryEnabled = value;
                    if (!value) {
                      _deliveryController.clear();
                    }
                    _recalculateTotals();
                  });
                },
                activeColor: ColorPalette.tealAccent,
              ),
            ],
          ),
          if (_deliveryEnabled) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _deliveryController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                hintText: 'ডেলিভারী চার্জ',
                hintStyle: GoogleFonts.notoSansBengali(color: Colors.grey),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: ColorPalette.slate200),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: ColorPalette.slate200),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: ColorPalette.tealAccent, width: 2),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBottomCheckoutBar() {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(
            top: BorderSide(color: ColorPalette.slate200),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'সর্বমোট',
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  formatTaka(_grandTotal),
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TourTarget(
              id: TourIds.sellContinue,
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _navigateToCheckout,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ColorPalette.tealAccent,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 2,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'এগিয়ে যান',
                        style: GoogleFonts.notoSansBengali(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.white),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditDialog(BuyingCartItem item, _ItemControllers controllers) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'পণ্য সম্পাদনা',
                style: GoogleFonts.notoSansBengali(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                item.productName,
                style: GoogleFonts.notoSansBengali(
                  fontSize: 14,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'পরিমান',
                          style: GoogleFonts.notoSansBengali(fontSize: 12),
                        ),
                        const SizedBox(height: 4),
                        TextField(
                          controller: controllers.qtyController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'দর',
                          style: GoogleFonts.notoSansBengali(fontSize: 12),
                        ),
                        const SizedBox(height: 4),
                        TextField(
                          controller: controllers.priceController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ColorPalette.tealAccent,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    'সংরক্ষণ করুন',
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ItemControllers {
  final TextEditingController qtyController;
  final TextEditingController priceController;

  _ItemControllers({
    required this.qtyController,
    required this.priceController,
  });

  void dispose() {
    qtyController.dispose();
    priceController.dispose();
  }
}
