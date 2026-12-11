import 'dart:io';
import 'package:flutter/material.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:flutter/services.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/models/product.dart';
import 'package:wavezly/screens/barcode_scanner_screen.dart' show BarcodeScannerScreen, BarcodeScannerMode;
import 'package:wavezly/widgets/product_image_picker.dart';
import 'package:wavezly/services/product_service.dart';
import 'package:wavezly/features/tour/practice_mode.dart';
import 'package:wavezly/features/tour/tour_step.dart';
import 'package:wavezly/features/tour/tour_target.dart';

// ============================================================================
// ENUMS
// ============================================================================

enum WarrantyUnit { day, month, year }

enum DiscountType { percent, amount }

enum ProductFormMode { create, edit }

// ============================================================================
// RESULT MODEL
// ============================================================================

class ProductFormResult {
  final String name;
  final double salePrice;
  final int stockQty;
  final double? purchasePrice;
  final String? categoryId;
  final String? subCategoryId;
  final String unit;
  final String? details;
  final String? barcode;
  final bool sellOnline;
  final bool wholesaleEnabled;
  final double? wholesalePrice;
  final int? wholesaleMinQty;
  final bool stockAlertEnabled;
  final int? minStockLevel;
  final bool vatEnabled;
  final double? vatPercent;
  final bool warrantyEnabled;
  final int? warrantyDuration;
  final WarrantyUnit? warrantyUnit;
  final String? serialNumber;
  final bool discountEnabled;
  final double? discountValue;
  final DiscountType? discountType;
  final List<String> imagePaths;
  final File? imageFile; // Newly selected image file (for add/edit)

  ProductFormResult({
    required this.name,
    required this.salePrice,
    required this.stockQty,
    this.purchasePrice,
    this.categoryId,
    this.subCategoryId,
    required this.unit,
    this.details,
    this.barcode,
    required this.sellOnline,
    required this.wholesaleEnabled,
    this.wholesalePrice,
    this.wholesaleMinQty,
    required this.stockAlertEnabled,
    this.minStockLevel,
    required this.vatEnabled,
    this.vatPercent,
    required this.warrantyEnabled,
    this.warrantyDuration,
    this.warrantyUnit,
    this.serialNumber,
    required this.discountEnabled,
    this.discountValue,
    this.discountType,
    required this.imagePaths,
    this.imageFile,
  });
}

// ============================================================================
// SHARED PRODUCT FORM BODY
// ============================================================================

class ProductFormBody extends StatefulWidget {
  final ProductFormMode mode;
  final Product? initialProduct;
  final String? preselectedGroup;
  final Function(ProductFormResult) onSubmit;
  final VoidCallback? onScanBarcode;

  const ProductFormBody({
    Key? key,
    required this.mode,
    this.initialProduct,
    this.preselectedGroup,
    required this.onSubmit,
    this.onScanBarcode,
  }) : super(key: key);

  @override
  State<ProductFormBody> createState() => _ProductFormBodyState();
}

class _ProductFormBodyState extends State<ProductFormBody> {
  // Colors
  static const Color primary = ColorPalette.primary;
  static const Color textDark = ColorPalette.gray900;
  static const Color textMuted = ColorPalette.gray500;
  static const Color borderColor = ColorPalette.gray300;
  static const Color cardBg = Colors.white;
  static const Color toggleBg = ColorPalette.canvas;

  // Form key
  final _formKey = GlobalKey<FormState>();

  // Services
  final ProductService _productService = ProductService();

  // Controllers - Basic Info
  late final TextEditingController _nameController;
  late final TextEditingController _salePriceController;
  late final TextEditingController _stockQtyController;
  late final TextEditingController _purchasePriceController;
  late final TextEditingController _barcodeController;

  // Controllers - Advanced Info
  late final TextEditingController _detailsController;
  late final TextEditingController _wholesalePriceController;
  late final TextEditingController _wholesaleMinQtyController;
  late final TextEditingController _minStockLevelController;
  late final TextEditingController _vatPercentController;
  late final TextEditingController _warrantyDurationController;
  late final TextEditingController _serialController;
  late final TextEditingController _discountValueController;

  // Dropdown values
  String? _selectedCategory;
  String? _selectedSubCategory;
  String _selectedUnit = 'ইউনিট';

  // Toggle states
  late bool _advancedExpanded;
  bool _sellOnline = false;
  bool _wholesaleEnabled = false;
  bool _stockAlertEnabled = false;
  bool _vatEnabled = false;
  bool _warrantyEnabled = false;
  bool _discountEnabled = false;
  bool _barcodeLinked = false;

  // Warranty & Discount dropdowns
  WarrantyUnit _warrantyUnit = WarrantyUnit.day;
  DiscountType _discountType = DiscountType.percent;

  // Images
  List<String> _imagePaths = [];
  File? _selectedImageFile; // Newly selected image file

  @override
  void initState() {
    super.initState();

    // Initialize controllers
    _nameController = TextEditingController();
    _salePriceController = TextEditingController();
    _stockQtyController = TextEditingController();
    _purchasePriceController = TextEditingController();
    _barcodeController = TextEditingController();
    _detailsController = TextEditingController();
    _wholesalePriceController = TextEditingController();
    _wholesaleMinQtyController = TextEditingController();
    _minStockLevelController = TextEditingController();
    _vatPercentController = TextEditingController();
    _warrantyDurationController = TextEditingController();
    _serialController = TextEditingController();
    _discountValueController = TextEditingController();

    // Advanced section: collapsed for a new product, open when editing or
    // when a category was preselected, so existing values stay visible.
    _advancedExpanded = widget.mode == ProductFormMode.edit ||
        widget.preselectedGroup != null;

    // Pre-fill data in edit mode
    if (widget.mode == ProductFormMode.edit && widget.initialProduct != null) {
      _prefillFormData(widget.initialProduct!);
    } else if (widget.preselectedGroup != null) {
      _selectedCategory = widget.preselectedGroup;
    }

    // Listen to barcode field changes to reset linked state if cleared
    _barcodeController.addListener(() {
      if (_barcodeController.text.isEmpty && _barcodeLinked) {
        setState(() {
          _barcodeLinked = false;
        });
      }
    });
  }

  void _prefillFormData(Product product) {
    _nameController.text = product.name ?? '';
    _salePriceController.text = (product.salePrice ?? product.cost ?? 0).toString();
    _stockQtyController.text = (product.quantity ?? 0).toString();
    _purchasePriceController.text = (product.cost ?? 0).toString();
    _barcodeController.text = product.barcode ?? '';
    _detailsController.text = product.description ?? '';
    _selectedCategory = product.group;
    _selectedUnit = 'ইউনিট';

    // Set barcode linked state if product has barcode
    if (product.barcode != null && product.barcode!.isNotEmpty) {
      _barcodeLinked = true;
    }

    // Warranty
    if (product.warrantyEnabled == true) {
      _warrantyEnabled = true;
      if (product.warrantyDuration != null) {
        _warrantyDurationController.text = '${product.warrantyDuration}';
      }
      _warrantyUnit = WarrantyUnit.values.firstWhere(
        (u) => u.name == product.warrantyUnit,
        orElse: () => WarrantyUnit.month,
      );
    }
    _serialController.text = product.serialNumber ?? '';

    // অনলাইনে বিক্রি
    _sellOnline = product.sellOnline ?? false;

    // Stock alert
    if (product.stockAlertEnabled == true) {
      _stockAlertEnabled = true;
      _minStockLevelController.text = (product.minStockLevel ?? 0).toString();
    }

    // Images
    if (product.image != null && product.image!.isNotEmpty) {
      _imagePaths = [product.image!];
    }
  }

  Future<void> _handleBarcodeScanner() async {
    // If external callback is provided, use it
    if (widget.onScanBarcode != null) {
      widget.onScanBarcode!();
      return;
    }

    // Otherwise, open barcode scanner in captureBarcode mode for new products
    try {
      final result = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const BarcodeScannerScreen(
            mode: BarcodeScannerMode.captureBarcode,
          ),
        ),
      );

      if (result != null && result is String) {
        // Check if barcode already exists
        final existingProduct = await _productService.getProductByBarcode(result);
        if (existingProduct != null) {
          final currentProductId = widget.initialProduct?.id;
          if (currentProductId == null || existingProduct.id != currentProductId) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'এই বারকোড ইতিমধ্যে "${existingProduct.name}" পণ্যে ব্যবহৃত হয়েছে',
                    style: const TextStyle(),
                  ),
                  backgroundColor: Colors.red,
                ),
              );
            }
            return;
          }
        }

        // Fill barcode field with scanned value and set linked state
        setState(() {
          _barcodeController.text = result;
          _barcodeLinked = true;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'বারকোড স্ক্যান করতে সমস্যা হয়েছে: $e',
              style: const TextStyle(),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _salePriceController.dispose();
    _stockQtyController.dispose();
    _purchasePriceController.dispose();
    _barcodeController.dispose();
    _detailsController.dispose();
    _wholesalePriceController.dispose();
    _wholesaleMinQtyController.dispose();
    _minStockLevelController.dispose();
    _vatPercentController.dispose();
    _warrantyDurationController.dispose();
    _serialController.dispose();
    _discountValueController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (_formKey.currentState?.validate() ?? false) {
      // Check for duplicate barcode
      final barcode = _barcodeController.text.trim();
      if (barcode.isNotEmpty) {
        final existingProduct = await _productService.getProductByBarcode(barcode);
        if (existingProduct != null) {
          // In edit mode, allow same barcode if it belongs to the current product
          final currentProductId = widget.initialProduct?.id;
          if (currentProductId == null || existingProduct.id != currentProductId) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'এই বারকোড ইতিমধ্যে "${existingProduct.name}" পণ্যে ব্যবহৃত হয়েছে',
                    style: const TextStyle(),
                  ),
                  backgroundColor: Colors.red,
                ),
              );
            }
            return;
          }
        }
      }

      final result = ProductFormResult(
        name: _nameController.text.trim(),
        salePrice: double.tryParse(_salePriceController.text) ?? 0,
        stockQty: int.tryParse(_stockQtyController.text) ?? 0,
        purchasePrice: double.tryParse(_purchasePriceController.text),
        categoryId: _selectedCategory,
        subCategoryId: _selectedSubCategory,
        unit: _selectedUnit,
        details: _detailsController.text.isEmpty ? null : _detailsController.text,
        barcode: barcode.isEmpty ? null : barcode,
        sellOnline: _sellOnline,
        wholesaleEnabled: _wholesaleEnabled,
        wholesalePrice: _wholesaleEnabled
            ? double.tryParse(_wholesalePriceController.text)
            : null,
        wholesaleMinQty: _wholesaleEnabled
            ? int.tryParse(_wholesaleMinQtyController.text)
            : null,
        stockAlertEnabled: _stockAlertEnabled,
        minStockLevel: _stockAlertEnabled
            ? int.tryParse(_minStockLevelController.text)
            : null,
        vatEnabled: _vatEnabled,
        vatPercent:
            _vatEnabled ? double.tryParse(_vatPercentController.text) : null,
        warrantyEnabled: _warrantyEnabled,
        warrantyDuration: _warrantyEnabled
            ? int.tryParse(_warrantyDurationController.text)
            : null,
        warrantyUnit: _warrantyEnabled ? _warrantyUnit : null,
        serialNumber: _warrantyEnabled && _serialController.text.trim().isNotEmpty
            ? _serialController.text.trim()
            : null,
        discountEnabled: _discountEnabled,
        discountValue: _discountEnabled
            ? double.tryParse(_discountValueController.text)
            : null,
        discountType: _discountEnabled ? _discountType : null,
        imagePaths: _imagePaths,
        imageFile: _selectedImageFile,
      );
      widget.onSubmit(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: ColorPalette.canvas,
      child: Column(
        children: [
          Expanded(
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  HkSpace.screenMargin,
                  HkSpace.gap,
                  HkSpace.screenMargin,
                  16,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildBasicInfoCard(),
                        const SizedBox(height: HkSpace.gap),
                        _buildPurchaseCard(),
                        const SizedBox(height: HkSpace.gap),
                        _buildAdvancedInfoCard(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          _buildFooter(),
        ],
      ),
    );
  }

  /// White card (radius 8, light shadow) that groups form fields.
  Widget _buildCard({required Widget child, EdgeInsetsGeometry? padding}) {
    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(HkRadius.card),
        boxShadow: ColorPalette.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      padding: padding ?? const EdgeInsets.all(HkSpace.cardPadding),
      child: child,
    );
  }

  // ==========================================================================
  // BASIC INFO CARD
  // ==========================================================================

  Widget _buildBasicInfoCard() {
    final strings = AppStrings.of(context);
    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildLabeledTextField(
            label: strings.productNameLabel,
            required: true,
            controller: _nameController,
            tourId: TourIds.productName,
            tourSample: strings.tourSampleProductName,
            placeholder: strings.productNameHint,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return strings.productNameRequired;
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          _buildLabeledTextField(
            label: strings.salePriceLabel,
            required: true,
            controller: _salePriceController,
            tourId: TourIds.productSalePrice,
            tourSample: '120',
            placeholder: strings.salePriceHint,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))],
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return strings.salePriceRequired;
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          _buildLabeledTextField(
            label: widget.mode == ProductFormMode.edit
                ? strings.stockCurrentLabel
                : strings.stockInHandLabel,
            required: false,
            controller: _stockQtyController,
            tourId: TourIds.productStock,
            tourSample: '10',
            placeholder: strings.stockQtyHint,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
          if (widget.mode == ProductFormMode.create) ...[
            const SizedBox(height: 12),
            HkInfoBox(text: strings.openingStockHint),
          ],
        ],
      ),
    );
  }

  Widget _buildPurchaseCard() {
    final strings = AppStrings.of(context);
    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildLabeledTextField(
            label: strings.purchasePriceLabel,
            required: false,
            controller: _purchasePriceController,
            tourId: TourIds.productBuyPrice,
            tourSample: '100',
            placeholder: strings.purchasePriceInputHint,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))],
          ),
          const SizedBox(height: 12),
          HkInfoBox(text: strings.purchasePriceHint),
        ],
      ),
    );
  }

  Widget _buildBarcodeField() {
    final strings = AppStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildLabeledTextField(
          label: strings.barcodeLabel,
          required: false,
          controller: _barcodeController,
          placeholder: strings.barcodeHint,
          suffixIcon: IconButton(
            tooltip: strings.hkScanBarcode,
            constraints: const BoxConstraints(
              minWidth: HkSize.minTap,
              minHeight: HkSize.minTap,
            ),
            icon: Icon(
              _barcodeLinked ? Icons.check_circle : Icons.qr_code_scanner,
              color: _barcodeLinked ? ColorPalette.success : primary,
            ),
            onPressed: _handleBarcodeScanner,
          ),
        ),
        if (_barcodeLinked) ...[
          const SizedBox(height: 12),
          _buildBarcodeSuccessUI(),
        ],
      ],
    );
  }

  // ==========================================================================
  // ADVANCED INFO CARD (ACCORDION)
  // ==========================================================================

  Widget _buildAdvancedInfoCard() {
    return _buildCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header row (48dp+ tap area)
          InkWell(
            onTap: () => setState(() => _advancedExpanded = !_advancedExpanded),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: HkSpace.cardPadding),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        AppStrings.of(context).productAdvancedInfo,
                        style: HkText.stat.copyWith(
                          color: primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    AnimatedRotation(
                      turns: _advancedExpanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: const Icon(Icons.expand_more,
                          color: primary, size: 28),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Content
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            child: _advancedExpanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(
                        HkSpace.cardPadding, 0, HkSpace.cardPadding, HkSpace.cardPadding),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Category dropdown with dynamic loading and inline add
                        _buildCategoryDropdown(),
                        const SizedBox(height: 16),
                        _buildDropdownField(
                          label: 'সাব ক্যাটাগরি',
                          value: _selectedSubCategory,
                          items: const ['--সাব ক্যাটাগরি--'],
                          onChanged: (v) =>
                              setState(() => _selectedSubCategory = v),
                        ),
                        const SizedBox(height: 16),
                        _buildDropdownField(
                          label: 'পণ্যের একক',
                          value: _selectedUnit,
                          items: const ['ইউনিট', 'পিস', 'কেজি', 'লিটার', 'প্যাকেট'],
                          onChanged: (v) =>
                              setState(() => _selectedUnit = v ?? 'ইউনিট'),
                        ),
                        const SizedBox(height: 16),
                        _buildBarcodeField(),
                        const SizedBox(height: 16),
                        _buildLabeledTextField(
                          label: 'পণ্যের বিস্তারিত',
                          required: false,
                          controller: _detailsController,
                          placeholder: 'পণ্যের বিস্তারিত (না দিলেও হবে)',
                          maxLines: 2,
                          labelColor: textMuted,
                        ),
                        const SizedBox(height: 16),

                        // Toggle: Sell Online
                        _buildToggleBlock(
                          title: 'অনলাইনে বিক্রি করতে চান?',
                          value: _sellOnline,
                          onChanged: (v) => setState(() => _sellOnline = v),
                        ),
                        const SizedBox(height: 12),

                        // Toggle: Wholesale
                        _buildToggleBlock(
                          title: 'পাইকারি বিক্রি করতে চান?',
                          value: _wholesaleEnabled,
                          onChanged: (v) =>
                              setState(() => _wholesaleEnabled = v),
                          expandedContent: _wholesaleEnabled
                              ? Row(
                                  children: [
                                    Expanded(
                                      child: _buildSmallTextField(
                                        label: 'পাইকারি মূল্য',
                                        controller: _wholesalePriceController,
                                        placeholder: 'পাইকারি মূল্য',
                                        keyboardType: TextInputType.number,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _buildSmallTextField(
                                        label: 'ন্যূনতম পরিমাণ',
                                        controller: _wholesaleMinQtyController,
                                        placeholder: 'ন্যূনতম পরিমাণ',
                                        keyboardType: TextInputType.number,
                                      ),
                                    ),
                                  ],
                                )
                              : null,
                        ),
                        const SizedBox(height: 12),

                        // Toggle: Stock Alert
                        _buildToggleBlock(
                          title: 'স্টক কমের এলার্ট?',
                          value: _stockAlertEnabled,
                          onChanged: (v) =>
                              setState(() => _stockAlertEnabled = v),
                          expandedContent: _stockAlertEnabled
                              ? _buildSmallTextField(
                                  label: 'মিনিমাম স্টক লেভেল',
                                  controller: _minStockLevelController,
                                  placeholder: 'মিনিমাম স্টক লেভেল',
                                  keyboardType: TextInputType.number,
                                )
                              : null,
                        ),
                        const SizedBox(height: 12),

                        // Toggle: VAT
                        _buildToggleBlock(
                          title: 'ভ্যাট প্রযোজ্য?',
                          value: _vatEnabled,
                          onChanged: (v) => setState(() => _vatEnabled = v),
                          expandedContent: _vatEnabled
                              ? _buildSmallTextField(
                                  label: 'ভ্যাট %',
                                  controller: _vatPercentController,
                                  placeholder:
                                      '[আপনার দোকানে বিক্রি হওয়া পণ্যের জন্য ভ্যাট শতাংশ (যদি থাকে)]',
                                  keyboardType: TextInputType.number,
                                )
                              : null,
                        ),
                        const SizedBox(height: 12),

                        // Toggle: Warranty
                        _buildToggleBlock(
                          title: 'ওয়ারেন্টি',
                          value: _warrantyEnabled,
                          onChanged: (v) =>
                              setState(() => _warrantyEnabled = v),
                          expandedContent: _warrantyEnabled
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                  Row(
                                  children: [
                                    Text(
                                      'বিক্রি থেকে শুরু করে',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: textMuted,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _buildMiniTextField(
                                        controller: _warrantyDurationController,
                                        placeholder: 'মেয়াদ',
                                        keyboardType: TextInputType.number,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    _buildPrimaryDropdown(
                                      value: _warrantyUnit,
                                      items: WarrantyUnit.values,
                                      labels: const ['দিন', 'মাস', 'বছর'],
                                      onChanged: (v) =>
                                          setState(() => _warrantyUnit = v!),
                                    ),
                                  ],
                                ),
                                  const SizedBox(height: 8),
                                  _buildMiniTextField(
                                    controller: _serialController,
                                    placeholder:
                                        'সিরিয়াল / IMEI (ঐচ্ছিক, বিক্রির সময় বদলানো যাবে)',
                                    keyboardType: TextInputType.text,
                                  ),
                                  ],
                                )
                              : null,
                        ),
                        const SizedBox(height: 12),

                        // Toggle: Discount
                        _buildToggleBlock(
                          title: 'ডিসকাউন্ট',
                          value: _discountEnabled,
                          onChanged: (v) =>
                              setState(() => _discountEnabled = v),
                          expandedContent: _discountEnabled
                              ? Row(
                                  children: [
                                    Text(
                                      'ডিসকাউন্টের পরিমাণ',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: textMuted,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _buildMiniTextField(
                                        controller: _discountValueController,
                                        placeholder: 'Discount',
                                        keyboardType: TextInputType.number,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    _buildPrimaryDropdown(
                                      value: _discountType,
                                      items: DiscountType.values,
                                      labels: const ['%', '৳'],
                                      onChanged: (v) =>
                                          setState(() => _discountType = v!),
                                    ),
                                  ],
                                )
                              : null,
                        ),
                        const SizedBox(height: 16),

                        // Product Images
                        _buildImagePickerSection(),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // FOOTER
  // ==========================================================================

  Widget _buildFooter() {
    final strings = AppStrings.of(context);
    return HkBottomActionBar(
      children: [
        TourTarget(
          id: TourIds.productSave,
          child: HkPrimaryButton(
            label: widget.mode == ProductFormMode.edit
                ? strings.productUpdateButton
                : strings.productSaveButton,
            onPressed: _handleSave,
          ),
        ),
      ],
    );
  }

  // ==========================================================================
  // HELPER WIDGETS
  // ==========================================================================

  Widget _buildLabeledTextField({
    required String label,
    required bool required,
    required TextEditingController controller,
    required String placeholder,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
    int maxLines = 1,
    Color labelColor = textDark,
    Widget? suffixIcon,
    String? tourId,
    String? tourSample,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            style: HkText.body.copyWith(color: labelColor),
            children: [
              TextSpan(text: label),
              if (required)
                const TextSpan(
                  text: ' *',
                  style: TextStyle(color: ColorPalette.danger),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        _tourField(
          tourId,
          tourSample == null ? null : () => controller.text = tourSample,
          TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            inputFormatters: inputFormatters,
            validator: validator,
            maxLines: maxLines,
            style: HkText.stat,
            decoration: InputDecoration(
              hintText: placeholder,
              hintStyle: HkText.stat.copyWith(color: AppTheme.textSecondary),
              filled: true,
              fillColor: cardBg,
              suffixIcon: suffixIcon,
              constraints: const BoxConstraints(minHeight: HkSize.button),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: borderColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: primary, width: 2),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Colors.red),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Colors.red, width: 2),
              ),
            ),
            cursorColor: primary,
          ),
        ),
      ],
    );
  }

  /// Wraps [field] as tour target [tourId] (when given).
  Widget _tourField(String? tourId, VoidCallback? autoFill, Widget field) =>
      tourId == null
          ? field
          : TourTarget(id: tourId, autoFill: autoFill, child: field);

  Widget _buildBarcodeSuccessUI() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.green.withOpacity(0.3),
          width: 2,
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle,
            color: Colors.green,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              AppStrings.of(context).barcodeLinked,
              style: TextStyle(
                fontSize: 14,
                color: Colors.green.shade700,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Build category dropdown with dynamic loading and inline add
  Widget _buildCategoryDropdown() {
    return StreamBuilder<List<String>>(
      stream: _productService.getProductGroupsStream(),
      builder: (context, snapshot) {
        // Loading state
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildCategoryDropdownPlaceholder(isLoading: true);
        }

        // Error state
        if (snapshot.hasError) {
          return _buildCategoryDropdownPlaceholder(
            isLoading: false,
            error: 'Error loading categories',
          );
        }

        // Get categories from stream
        final categories = snapshot.data ?? [];

        // Build dropdown items: [existing categories] + "+ Add Category"
        final dropdownItems = [
          if (categories.isNotEmpty) ...categories,
          '+ নতুন ক্যাটাগরি',
        ];

        // Current value validation
        String? displayValue = _selectedCategory;
        if (displayValue != null && !categories.contains(displayValue)) {
          // If selected category doesn't exist in list anymore, clear it
          displayValue = null;
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ক্যাটাগরি',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: textMuted,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: borderColor),
              ),
              child: DropdownButtonFormField<String>(
                value: displayValue,
                decoration: const InputDecoration(
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  border: InputBorder.none,
                ),
                hint: const Text('ক্যাটাগরি নির্বাচন করুন'),
                icon: const Icon(Icons.expand_more, color: textMuted),
                dropdownColor: cardBg,
                style: const TextStyle(
                  fontSize: 16,
                  color: textDark,
                ),
                items: dropdownItems.map((item) {
                  // Special styling for "+ Add Category" option
                  if (item == '+ নতুন ক্যাটাগরি') {
                    return DropdownMenuItem(
                      value: item,
                      child: Row(
                        children: [
                          Icon(Icons.add_circle_outline, color: primary, size: 20),
                          const SizedBox(width: 8),
                          Text(item, style: TextStyle(color: primary)),
                        ],
                      ),
                    );
                  }
                  return DropdownMenuItem(
                    value: item,
                    child: Text(item),
                  );
                }).toList(),
                onChanged: (value) async {
                  if (value == '+ নতুন ক্যাটাগরি') {
                    // Show add category dialog
                    await _showAddCategoryDialog();
                  } else {
                    setState(() => _selectedCategory = value);
                  }
                },
              ),
            ),
          ],
        );
      },
    );
  }

  // Placeholder widget for loading/error states
  Widget _buildCategoryDropdownPlaceholder({
    required bool isLoading,
    String? error,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ক্যাটাগরি',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: textMuted,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 50,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor),
            color: isLoading ? toggleBg : cardBg,
          ),
          child: Center(
            child: isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    error ?? 'No categories',
                    style: TextStyle(color: textMuted, fontSize: 14),
                  ),
          ),
        ),
      ],
    );
  }

  // Show dialog to add new category
  Future<void> _showAddCategoryDialog() async {
    final controller = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('নতুন ক্যাটাগরি'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'ক্যাটাগরির নাম লিখুন',
            border: OutlineInputBorder(),
          ),
          textCapitalization: TextCapitalization.words,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('বাতিল'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: primary),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('যুক্ত করুন'),
          ),
        ],
      ),
    );

    if (result == true && controller.text.trim().isNotEmpty) {
      try {
        // Add category via service
        final categoryName = controller.text.trim();
        // A practice tour never saves; the category is only selected.
        if (!PracticeMode.isActive) {
          await _productService.addProductGroup(categoryName);
        }

        // Set as selected category
        setState(() => _selectedCategory = categoryName);

        // Show success message
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('ক্যাটাগরি "$categoryName" যুক্ত হয়েছে'),
              backgroundColor: primary,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (e) {
        // Show error message (e.g., duplicate category)
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceAll('Exception: ', '')),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    }
  }

  Widget _buildDropdownField({
    required String label,
    required String? value,
    required List<String> items,
    required void Function(String?) onChanged,
  }) {
    // Build items list - include the current value if it's not in the list
    final List<String> dropdownItems = [...items];
    if (value != null && !items.contains(value)) {
      dropdownItems.insert(0, value);
    }

    // Ensure value is valid
    final String? dropdownValue = (value != null && dropdownItems.contains(value))
        ? value
        : dropdownItems.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: textMuted,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor),
          ),
          child: DropdownButtonFormField<String>(
            value: dropdownValue,
            decoration: const InputDecoration(
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              border: InputBorder.none,
            ),
            icon: const Icon(Icons.expand_more, color: textMuted),
            dropdownColor: cardBg,
            style: const TextStyle(
              fontSize: 16,
              color: textDark,
            ),
            items: dropdownItems
                .map((item) => DropdownMenuItem(
                      value: item,
                      child: Text(item),
                    ))
                .toList(),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _buildToggleBlock({
    required String title,
    required bool value,
    required void Function(bool) onChanged,
    Widget? expandedContent,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: toggleBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: textDark,
                  ),
                ),
              ),
              Switch(
                value: value,
                onChanged: onChanged,
                activeColor: primary,
                activeTrackColor: primary.withOpacity(0.5),
                inactiveThumbColor: Colors.white,
                inactiveTrackColor: const Color(0xFFCBD5E1),
              ),
            ],
          ),
          if (expandedContent != null) ...[
            const SizedBox(height: 12),
            expandedContent,
          ],
        ],
      ),
    );
  }

  Widget _buildSmallTextField({
    required String label,
    required TextEditingController controller,
    required String placeholder,
    TextInputType? keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: textMuted,
          ),
        ),
        const SizedBox(height: 4),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: keyboardType == TextInputType.number
              ? [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))]
              : null,
          style: const TextStyle(
            fontSize: 14,
            color: textDark,
          ),
          decoration: InputDecoration(
            hintText: placeholder,
            hintStyle: TextStyle(
              fontSize: 14,
              color: textMuted.withOpacity(0.7),
            ),
            filled: true,
            fillColor: cardBg,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: borderColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: primary, width: 2),
            ),
          ),
          cursorColor: primary,
        ),
      ],
    );
  }

  Widget _buildMiniTextField({
    required TextEditingController controller,
    required String placeholder,
    TextInputType? keyboardType,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: keyboardType == TextInputType.number
          ? [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))]
          : null,
      style: const TextStyle(
        fontSize: 14,
        color: textDark,
      ),
      decoration: InputDecoration(
        hintText: placeholder,
        hintStyle: TextStyle(
          fontSize: 14,
          color: textMuted.withOpacity(0.7),
        ),
        filled: true,
        fillColor: cardBg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: primary, width: 2),
        ),
      ),
      cursorColor: primary,
    );
  }

  Widget _buildPrimaryDropdown<T>({
    required T value,
    required List<T> items,
    required List<String> labels,
    required void Function(T?) onChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: primary,
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          dropdownColor: primary,
          icon: const Icon(Icons.expand_more, color: Colors.white, size: 20),
          style: const TextStyle(
            fontSize: 14,
            color: Colors.white,
          ),
          items: List.generate(
            items.length,
            (i) => DropdownMenuItem(
              value: items[i],
              child: Text(
                labels[i],
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildImagePickerSection() {
    // Get current image URL from imagePaths (for edit mode)
    final currentImageUrl = _imagePaths.isNotEmpty ? _imagePaths.first : null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'পণ্যের ছবি',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: textDark,
            ),
          ),
          const SizedBox(height: 12),
          ProductImagePicker(
            currentImageUrl: currentImageUrl,
            onImageSelected: (File? imageFile) {
              setState(() {
                _selectedImageFile = imageFile;
                // Clear old imagePaths when new image is selected
                if (imageFile != null) {
                  _imagePaths.clear();
                }
              });
            },
            onImageDeleted: () {
              setState(() {
                _selectedImageFile = null;
                _imagePaths.clear();
              });
            },
          ),
        ],
      ),
    );
  }
}
