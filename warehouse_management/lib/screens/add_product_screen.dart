import 'package:flutter/material.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/widgets/product_form_body.dart';

// Export shared types for backward compatibility
export 'package:wavezly/widgets/product_form_body.dart'
    show WarrantyUnit, DiscountType, ProductFormResult;

// Alias for backward compatibility
typedef AddProductResult = ProductFormResult;

// ============================================================================
// ADD PRODUCT SCREEN - Uses shared ProductFormBody
// ============================================================================

class AddProductScreen extends StatelessWidget {
  final VoidCallback? onBack;
  final VoidCallback? onHelp;
  final VoidCallback? onScanBarcode;
  final String? group; // Pre-selected category/group

  const AddProductScreen({
    Key? key,
    this.onBack,
    this.onHelp,
    this.onScanBarcode,
    this.group,
  }) : super(key: key);

  void _handleSubmit(BuildContext context, ProductFormResult result) {
    // Return result to caller
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorPalette.canvas,
      appBar: _buildHeader(context),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // TODO(F13): the reference design shows an "এক ছবিতে অনেক প্রোডাক্ট আপলোড
            // করুন" (add many products from one photo) banner here, then
            // "অথবা ম্যানুয়ালি পণ্য যোগ করুন". Not part of this task.
            Expanded(
              child: ProductFormBody(
                mode: ProductFormMode.create,
                preselectedGroup: group,
                onSubmit: (result) => _handleSubmit(context, result),
                onScanBarcode: onScanBarcode,
              ),
            ),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildHeader(BuildContext context) {
    return HkAppBar(
      title: AppStrings.maybeOf(context).addProduct,
      onBack: onBack ?? () => Navigator.of(context).pop(),
      actions: [
        HkIconButton(
          icon: Icons.help_outline,
          filled: true,
          tooltip: AppStrings.maybeOf(context).hkHelp,
          onPressed: onHelp ?? () {},
        ),
      ],
    );
  }
}
