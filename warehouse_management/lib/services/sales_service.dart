import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/models/sale.dart';
import 'package:wavezly/models/sale_item.dart';
import 'package:wavezly/models/cart_item.dart';
import 'package:wavezly/models/warranty.dart';
import 'package:wavezly/repositories/sales_repository.dart';
import 'package:wavezly/services/sms_service.dart';

/// SalesService - Backward-compatible facade over SalesRepository
/// Maintains existing public API while using offline-first repository internally
class SalesService {
  final SalesRepository _repository = SalesRepository();

  /// Moves the record to the recycle bin (restorable for 30 days).
  Future<void> deleteSale(String id) => _repository.deleteSale(id);

  /// Generate sale number (now handled locally by repository)
  Future<String> generateSaleNumber() async {
    // Generate local sale number format: S-YYYYMMDD-XXXXX
    final timestamp = DateTime.now();
    final dateStr = '${timestamp.year}${timestamp.month.toString().padLeft(2, '0')}${timestamp.day.toString().padLeft(2, '0')}';
    final random = timestamp.millisecondsSinceEpoch % 100000;
    return 'S-$dateStr-${random.toString().padLeft(5, '0')}';
  }

  /// Check which product IDs are missing from server (legacy - no longer needed for offline-first)
  Future<List<String>> findMissingProductIds(List<String> productIds) async {
    // Offline-first: Always return empty (products are local)
    return [];
  }

  /// Validate UUID format
  bool _isValidUUID(String? id) {
    if (id == null || id.isEmpty) return false;
    final uuidPattern = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
      caseSensitive: false,
    );
    return uuidPattern.hasMatch(id);
  }

  /// Process sale - now uses offline-first repository
  Future<String> processSale(
    Sale sale,
    List<CartItem> cartItems, {
    List<WarrantyDraft> warranties = const [],
    String? warrantyCustomerId,
  }) async {
    // Validate product IDs (basic format check)
    final productIds = cartItems
        .map((item) => item.product.id)
        .where((id) => id != null && id.isNotEmpty)
        .cast<String>()
        .toList();

    for (final id in productIds) {
      if (!_isValidUUID(id)) {
        throw Exception(
          'পণ্যটি সঠিক নয়। আবার চেষ্টা করুন।',
        );
      }
    }

    try {
      return await _repository.processSale(
        sale,
        cartItems,
        warranties: warranties,
        warrantyCustomerId: warrantyCustomerId,
      );
    } catch (e) {
      throw Exception('বিক্রয় প্রক্রিয়া সম্পূর্ণ করা সম্ভব হয়নি: ${e.toString()}');
    }
  }

  /// Sends the receipt SMS of a saved sale through the `send_sms` function
  /// and records it on the sale when it went out. Never throws: the result
  /// says whether it was sent.
  Future<SmsResponse> sendReceiptSms({
    required String saleId,
    required String phone,
    required double totalAmount,
    String? saleNumber,
    String? customerName,
    double dueAmount = 0,
  }) async {
    try {
      var number = saleNumber;
      if (number == null || number.isEmpty) {
        number = (await _repository.getSaleById(saleId))?.saleNumber;
      }
      final shop = await SmsService.loadShopIdentity();
      final response = await SmsService().sendSaleReceipt(
        phone: phone,
        totalAmount: totalAmount,
        customerName: customerName,
        saleNumber: number,
        saleId: saleId,
        dueAmount: dueAmount,
        shopName: shop.name,
        shopPhone: shop.phone,
      );
      if (response.success) {
        try {
          await _repository.markReceiptSmsSent(saleId);
        } catch (e) {
          // The SMS went out; only the flag on the sale is missing.
          print('Could not mark receipt SMS sent: $e');
        }
      }
      return response;
    } catch (e) {
      return SmsResponse(
        success: false,
        message: 'রিসিট এসএমএস পাঠানো যায়নি',
        code: 'RECEIPT_ERROR',
      );
    }
  }

  /// Records that the receipt SMS of a sale was sent.
  Future<void> markReceiptSmsSent(String saleId) =>
      _repository.markReceiptSmsSent(saleId);

  /// Process quick cash sale - uses offline-first repository
  Future<String> processQuickCashSale({
    required String userId,
    required double cashReceived,
    String? customerMobile,
    double? profitMargin,
    String? productDetails,
    bool receiptSmsEnabled = true,
    DateTime? saleDate,
    String? photoUrl,
  }) async {
    try {
      return await _repository.processQuickCashSale(
        cashReceived: cashReceived,
        customerMobile: customerMobile,
        profitMargin: profitMargin,
        productDetails: productDetails,
        receiptSmsEnabled: receiptSmsEnabled,
        saleDate: saleDate,
        photoUrl: photoUrl,
      );
    } catch (e) {
      throw Exception('Quick cash sale failed: ${e.toString()}');
    }
  }

  /// Get sale by ID - reads from local database
  Future<Sale> getSaleById(String saleId) async {
    final sale = await _repository.getSaleById(saleId);
    if (sale == null) {
      throw Exception('Sale not found');
    }
    return sale;
  }

  /// Get sale items - returns stream (convert to future for backward compatibility)
  Future<List<SaleItem>> getSaleItems(String saleId) async {
    return await _repository.getSaleItems(saleId).first;
  }

  /// Get all sales - returns stream (convert to future for backward compatibility)
  Future<List<Sale>> getAllSales() async {
    try {
      return await _repository.getAllSales().first;
    } catch (e) {
      throw Exception('বিক্রয় তথ্য লোড করতে সমস্যা হয়েছে: ${e.toString()}');
    }
  }
}
