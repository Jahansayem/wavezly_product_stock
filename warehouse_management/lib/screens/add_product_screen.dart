import 'package:flutter/material.dart';
import 'package:wavezly/localization/app_strings.dart';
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
      appBar: _buildHeader(context),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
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
      title: 'প্রোডাক্ট যুক্ত করুন',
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
