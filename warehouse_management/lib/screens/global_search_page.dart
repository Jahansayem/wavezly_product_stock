import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/models/product.dart';
import 'package:wavezly/services/product_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/product_card.dart';

class GlobalSearchPage extends StatefulWidget {
  const GlobalSearchPage({Key? key}) : super(key: key);

  @override
  State<GlobalSearchPage> createState() => _GlobalSearchPageState();
}

class _GlobalSearchPageState extends State<GlobalSearchPage> {
  final ProductService _productService = ProductService();
  FocusNode? inputFieldNode;
  String searchQuery = '';

  @override
  void initState() {
    super.initState();
    inputFieldNode = FocusNode();
  }

  @override
  void dispose() {
    inputFieldNode!.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: HkAppBar(
        titleWidget: TextFormField(
          focusNode: inputFieldNode,
          autofocus: true,
          initialValue: searchQuery,
          onFieldSubmitted: (value) {
            setState(() {
              searchQuery = value;
              FocusScope.of(context).requestFocus(inputFieldNode);
            });
          },
          textInputAction: TextInputAction.search,
          key: UniqueKey(),
          keyboardType: TextInputType.text,
          style: HkText.title,
          decoration: InputDecoration(
            border: InputBorder.none,
            isDense: true,
            hintText: "Product Name",
            filled: true,
            fillColor: Colors.transparent,
            hintStyle: HkText.title.copyWith(
              color: HkText.title.color?.withValues(alpha: 0.58),
            ),
          ),
          cursorColor: ColorPalette.timberGreen,
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: HkSpace.screenMargin),
              child: SizedBox(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 20),
                    Expanded(
                      child: searchQuery.isEmpty
                          ? const SizedBox()
                          : FutureBuilder<List<Product>>(
                              future:
                                  _productService.searchProducts(searchQuery),
                              builder: (
                                BuildContext context,
                                AsyncSnapshot<List<Product>> snapshot,
                              ) {
                                if (snapshot.connectionState ==
                                    ConnectionState.waiting) {
                                  return const Center(
                                    child: SizedBox(
                                      height: 40,
                                      width: 40,
                                      child: CircularProgressIndicator(
                                        color: Colors.black,
                                      ),
                                    ),
                                  );
                                }
                                if (!snapshot.hasData) {
                                  return const SizedBox();
                                }
                                final products = snapshot.data!;
                                if (products.isEmpty) {
                                  return const Center(
                                    child: Text(
                                      'No products found',
                                      style: TextStyle(
                                        fontFamily: "Nunito",
                                        fontSize: 16,
                                        color: ColorPalette.nileBlue,
                                      ),
                                    ),
                                  );
                                }
                                return ListView.builder(
                                  itemCount: products.length,
                                  itemBuilder:
                                      (BuildContext context, int index) {
                                    return ProductCard(
                                      product: products[index],
                                      docID: products[index].id!,
                                    );
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
