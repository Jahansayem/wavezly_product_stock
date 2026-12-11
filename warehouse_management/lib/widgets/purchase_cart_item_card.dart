import 'package:flutter/material.dart';
import 'package:wavezly/features/tour/tour_target.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:wavezly/models/buying_cart_item.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';

class PurchaseCartItemCard extends StatelessWidget {
  final BuyingCartItem item;
  final TextEditingController qtyController;
  final TextEditingController priceController;
  final VoidCallback onBarcodePressed;
  final VoidCallback onExpiryPressed;
  final VoidCallback onEditPressed;
  final VoidCallback onRemove;

  /// Marks the quantity field as this tour target (অ্যাপ ট্রেইনিং).
  final String? qtyTourId;

  const PurchaseCartItemCard({
    Key? key,
    required this.item,
    required this.qtyController,
    required this.priceController,
    required this.onBarcodePressed,
    required this.onExpiryPressed,
    required this.onEditPressed,
    required this.onRemove,
    this.qtyTourId,
  }) : super(key: key);

  String get _totalFormatted {
    double qty = double.tryParse(qtyController.text) ?? 0.0;
    double price = double.tryParse(priceController.text) ?? 0.0;
    double total = qty * price;
    return formatTaka(total);
  }

  Widget _qtyTarget(Widget field) => qtyTourId == null
      ? field
      : TourTarget(
          id: qtyTourId!,
          autoFill: () => qtyController.text = '1',
          child: field,
        );

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColorPalette.slate200),
      ),
      child: Column(
        children: [
          // Action buttons row
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 8, left: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _buildActionButton(
                  icon: Icons.qr_code_scanner_outlined,
                  label: 'বারকোড',
                  onPressed: onBarcodePressed,
                ),
                const SizedBox(width: 6),
                _buildActionButton(
                  icon: Icons.calendar_today_outlined,
                  label: 'মেয়াদ',
                  onPressed: onExpiryPressed,
                ),
                const SizedBox(width: 6),
                _buildActionButton(
                  icon: Icons.edit_outlined,
                  label: 'এডিট',
                  onPressed: onEditPressed,
                ),
              ],
            ),
          ),
          // Item content row
          Padding(
            padding: const EdgeInsets.only(left: 12, right: 12, bottom: 10, top: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Product image and name
                SizedBox(
                  width: 80,
                  child: Column(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: ColorPalette.slate200),
                        ),
                        child: item.imageUrl != null && item.imageUrl!.isNotEmpty
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: CachedNetworkImage(
                                  imageUrl: item.imageUrl!,
                                  fit: BoxFit.cover,
                                  placeholder: (context, url) => const Center(
                                    child: SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    ),
                                  ),
                                  errorWidget: (context, url, error) => Icon(
                                    Icons.shopping_bag_outlined,
                                    color: ColorPalette.tealAccent,
                                    size: 22,
                                  ),
                                ),
                              )
                            : Icon(
                                Icons.shopping_bag_outlined,
                                color: ColorPalette.tealAccent,
                                size: 22,
                              ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.productName,
                        style: GoogleFonts.notoSansBengali(
                          fontSize: 9,
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                // Qty, Price, Total inputs
                Expanded(
                  child: Row(
                    children: [
                      // Quantity input
                      Expanded(
                        child: _qtyTarget(
                          TextField(
                          controller: qtyController,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.notoSansBengali(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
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
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 10,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            isDense: true,
                          ),
                        ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Price input
                      Expanded(
                        child: TextField(
                          controller: priceController,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.notoSansBengali(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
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
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 10,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Total (read-only)
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.grey[50],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: ColorPalette.slate200),
                          ),
                          child: Text(
                            _totalFormatted,
                            style: GoogleFonts.notoSansBengali(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: ColorPalette.slate200),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: ColorPalette.tealAccent,
            ),
            const SizedBox(width: 3),
            Text(
              label,
              style: GoogleFonts.notoSansBengali(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
