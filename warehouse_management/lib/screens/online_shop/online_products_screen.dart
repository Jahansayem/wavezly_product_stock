import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/models/product.dart';
import 'package:wavezly/screens/product_details_screen.dart';
import 'package:wavezly/services/product_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/widgets/gradient_app_bar.dart';

/// Products marked "অনলাইনে বিক্রি" (the sell-online flag on the product form).
class OnlineProductsScreen extends StatefulWidget {
  const OnlineProductsScreen({super.key});

  @override
  State<OnlineProductsScreen> createState() => _OnlineProductsScreenState();
}

class _OnlineProductsScreenState extends State<OnlineProductsScreen> {
  final ProductService _productService = ProductService();
  List<Product>? _products;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final products = await _productService.getOnlineProducts();
      if (mounted) setState(() => _products = products);
    } catch (e) {
      debugPrint('OnlineProductsScreen load error: $e');
      if (mounted) setState(() => _products = const []);
    }
  }

  Future<void> _open(Product product) async {
    if (product.id == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ProductDetailsScreen(product: product, docID: product.id!),
      ),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final products = _products;
    return Scaffold(
      backgroundColor: ColorPalette.gray100,
      appBar: GradientAppBar(
        title: Text(
          'অনলাইন প্রোডাক্ট',
          style: GoogleFonts.anekBangla(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
      ),
      body: products == null
          ? const Center(
              child: CircularProgressIndicator(color: ColorPalette.blue600),
            )
          : RefreshIndicator(
              color: ColorPalette.blue600,
              onRefresh: _load,
              child: products.isEmpty
                  ? _buildEmpty()
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: products.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) => _ProductRow(
                        product: products[i],
                        onTap: () => _open(products[i]),
                      ),
                    ),
            ),
    );
  }

  Widget _buildEmpty() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 60),
        const Icon(
          Icons.inventory_2_outlined,
          size: 64,
          color: ColorPalette.gray400,
        ),
        const SizedBox(height: 16),
        Text(
          'এখনো কোনো অনলাইন প্রোডাক্ট নেই',
          textAlign: TextAlign.center,
          style: GoogleFonts.anekBangla(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: ColorPalette.gray800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'প্রোডাক্ট যুক্ত বা এডিট করার সময় "অনলাইনে বিক্রি" চালু করুন, '
          'তাহলে প্রোডাক্টটি এখানে দেখাবে।',
          textAlign: TextAlign.center,
          style: GoogleFonts.anekBangla(
            fontSize: 14,
            color: ColorPalette.gray500,
          ),
        ),
      ],
    );
  }
}

class _ProductRow extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;

  const _ProductRow({required this.product, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final image = product.image;
    final hasNetworkImage = image != null && image.startsWith('http');
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 48,
                  height: 48,
                  color: ColorPalette.blue50,
                  child: hasNetworkImage
                      ? Image.network(
                          image,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.inventory_2_outlined,
                            color: ColorPalette.blue600,
                          ),
                        )
                      : const Icon(
                          Icons.inventory_2_outlined,
                          color: ColorPalette.blue600,
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.anekBangla(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: ColorPalette.gray900,
                      ),
                    ),
                    Text(
                      'স্টক: ${NumberFormatter.formatIntToBengali(product.quantity ?? 0)}',
                      style: GoogleFonts.anekBangla(
                        fontSize: 12,
                        color: ColorPalette.gray500,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                NumberFormatter.formatCurrencyInt(product.salePrice ?? 0),
                style: GoogleFonts.anekBangla(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: ColorPalette.blue600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
