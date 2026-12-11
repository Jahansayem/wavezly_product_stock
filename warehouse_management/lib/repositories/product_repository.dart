import 'package:wavezly/features/tour/practice_mode.dart';
import 'dart:io';
import 'package:uuid/uuid.dart';
import '../models/product.dart';
import '../models/stock_movement.dart';
import '../services/stock_movement_service.dart';
import '../database/dao/product_dao.dart';
import '../services/billing_access_service.dart';
import '../sync/sync_service.dart';
import '../sync/connectivity_service.dart';
import '../services/image_storage_service.dart';
import '../config/supabase_config.dart';
import '../config/sync_config.dart';
import '../services/soft_delete_service.dart';

class ProductRepository {
  final ProductDao _productDao = ProductDao();
  final SyncService _syncService = SyncService();
  final ConnectivityService _connectivity = ConnectivityService();
  final ImageStorageService _imageService = ImageStorageService();
  final StockMovementService _stockMovements = StockMovementService();
  static final RegExp _uuidV4Like = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
  );

  String get _userId {
    final currentUser = SupabaseConfig.client.auth.currentUser;
    if (currentUser == null) {
      print('❌ ERROR: No authenticated user in ProductRepository');
      throw Exception('No authenticated user. Please login first.');
    }
    print('🔑 [ProductRepository] _userId getter called: ${currentUser.id}');
    return currentUser.id;
  }

  // READ: Offline-first - return local data immediately, sync in background
  Stream<List<Product>> getAllProducts() {
    final userId = _userId;
    print('📖 [ProductRepository] getAllProducts() called with userId: $userId');

    // Trigger background sync if online
    if (_connectivity.isOnline) {
      _syncService.syncProductsInBackground();
    }

    // Return local data stream
    return _productDao.getAllProducts(userId);
  }

  // READ: Local-only - return local data stream WITHOUT triggering sync
  // Used in Sales Screen to avoid server pressure
  Stream<List<Product>> getAllProductsLocalOnly() {
    final userId = _userId;
    print('📖 [ProductRepository] getAllProductsLocalOnly() called with userId: $userId (NO SYNC)');

    // Return local data stream directly - NO sync trigger
    return _productDao.getAllProducts(userId);
  }

  Stream<List<Product>> getProductsByGroup(String group) {
    if (_connectivity.isOnline) {
      _syncService.syncProductsInBackground();
    }

    return _productDao.getProductsByGroup(_userId, group);
  }

  // WRITE: Save locally + queue for sync
  Future<void> addProduct(Product product, {File? imageFile}) async {
    PracticeMode.ensureCanWrite('addProduct');
    try {
      await BillingAccessService.instance.ensureCanWrite();
      final userId = _userId;
      // Generate ID if not present
      product.id ??= const Uuid().v4();
      print('➕ [ProductRepository] addProduct() START - userId: $userId, productId: ${product.id}, name: ${product.name}');

      // Handle image upload
      if (imageFile != null) {
        if (await _connectivity.checkOnline()) {
          // Online: upload immediately
          try {
            product.image = await _imageService.uploadProductImage(imageFile);
          } catch (e) {
            print('Image upload failed, will retry later: $e');
            // Continue with product creation, image can be uploaded later
          }
        } else {
          // Offline: Store image path locally (could implement local image storage here)
          print('Offline: Image will be uploaded when online');
          // For now, skip image when offline
          product.image = null;
        }
      }

      // Insert to local database
      print('💾 [ProductRepository] Inserting to local SQLite with userId: $userId');
      await _productDao.insertProduct(product, userId);

      // Opening stock goes into the stock ledger.
      final openingQty = product.quantity ?? 0;
      if (openingQty != 0) {
        await _stockMovements.recordChanges(
          [
            StockChange(
              productId: product.id!,
              productName: product.name ?? '',
              before: 0,
              after: openingQty,
            ),
          ],
          type: StockMovementType.opening,
        );
      }

      // Queue for sync
      final data = product.toMap();
      data['user_id'] = userId;
      data['id'] = product.id;
      data['product_group'] ??= '';  // Ensure not null for Supabase

      print('📤 [ProductRepository] Queuing sync operation for product ${product.id}');
      await _syncService.queueOperation(
        operation: SyncConfig.operationInsert,
        tableName: 'products',
        recordId: product.id!,
        data: data,
      );

      // Trigger immediate sync if online
      if (await _connectivity.checkOnline()) {
        print('🌐 [ProductRepository] Online - attempting direct Supabase sync');
        try {
          await _directSupabaseInsert(product, userId);
          print('✅ [ProductRepository] Direct sync successful');
        } catch (e, stackTrace) {
          print('❌ [ProductRepository] Direct sync FAILED: $e');
          print('Stack trace: $stackTrace');
          print('📋 Sync queue will retry on next periodic sync');
        }
      } else {
        print('📴 [ProductRepository] Offline - sync queue will handle when online');
      }

      print('✅ [ProductRepository] addProduct() COMPLETE for product ${product.id}');
    } catch (e) {
      print('❌ [ProductRepository] addProduct() FAILED: $e');
      rethrow;
    }
  }

  Future<void> updateProduct(String id, Product product, {File? newImageFile}) async {
    await BillingAccessService.instance.ensureCanWrite();
    final userId = _userId;

    // Handle image replacement (best-effort, non-blocking)
    if (newImageFile != null && await _connectivity.checkOnline()) {
      try {
        final currentProduct = await _productDao.getProductById(id, userId: userId);
        final oldImageUrl = currentProduct?.image;

        final newImageUrl = await _imageService.replaceProductImage(
          newImageFile: newImageFile,
          oldImageUrl: oldImageUrl,
        );
        product.image = newImageUrl;
      } catch (e) {
        print('⚠️ Image replacement failed, continuing with update: $e');
      }
    }

    // PRIMARY SUCCESS PATH: Update local database
    // If this fails, it's a real error - rethrow
    final stockBefore = await _productDao.readStock(id, userId);
    try {
      await _productDao.updateProduct(id, product, userId);
      print('✅ [ProductRepository] Local product update successful for id: $id');
    } catch (e) {
      print('❌ [ProductRepository] Local product update FAILED: $e');
      rethrow; // Real failure - local DB update failed
    }

    // A quantity edited on the product form is a manual adjustment.
    if (stockBefore != null && product.quantity != null) {
      await _stockMovements.recordChanges(
        [
          StockChange(
            productId: id,
            productName: product.name ?? stockBefore.name,
            before: stockBefore.quantity,
            after: product.quantity!,
          ),
        ],
        type: StockMovementType.adjustment,
      );
    }

    // SECONDARY: Queue for sync (best-effort, offline-first)
    // If sync fails, log warning but do NOT throw - local update already succeeded
    try {
      // Skip remote sync for non-UUID ids to prevent Supabase SQL/UUID errors
      if (!_uuidV4Like.hasMatch(id)) {
        print('⚠️ [ProductRepository] Skipping remote sync for non-UUID product id: $id');
        return; // Local update succeeded, skip sync
      }

      // Build minimal update payload - only necessary fields
      final data = {
        'id': id,
        'user_id': userId,
        'name': product.name,
        'cost': product.cost,
        'sale_price': product.salePrice,
        'wholesale_price': product.wholesalePrice,
        'quantity': product.quantity,
        'product_group': product.group ?? '',
        'description': product.description,
        'barcode': product.barcode,
        'stock_alert_enabled': product.stockAlertEnabled,
        'min_stock_level': product.minStockLevel,
        'image_url': product.image,
        if (product.sellOnline != null) 'sell_online': product.sellOnline,
        if (product.warrantyEnabled != null) ...{
          'warranty_enabled': product.warrantyEnabled,
          'warranty_duration':
              product.warrantyEnabled! ? product.warrantyDuration : null,
          'warranty_unit':
              product.warrantyEnabled! ? product.warrantyUnit : null,
          'serial_number': product.serialNumber,
        },
        'updated_at': DateTime.now().toIso8601String(),
      };

      await _syncService.queueOperation(
        operation: SyncConfig.operationUpdate,
        tableName: 'products',
        recordId: id,
        data: data,
      );
      print('✅ [ProductRepository] Sync operation queued for product: $id');

      // Trigger immediate sync if online (best-effort)
      if (await _connectivity.checkOnline()) {
        try {
          _syncService.syncNow();
          print('✅ [ProductRepository] Immediate sync triggered');
        } catch (e) {
          print('⚠️ [ProductRepository] Immediate sync failed (will retry later): $e');
          // Don't rethrow - sync queue will handle retry
        }
      }
    } catch (e) {
      print('⚠️ [ProductRepository] Sync queue/trigger failed (non-fatal): $e');
      // Don't rethrow - local update succeeded, sync can retry later
    }
  }

  /// Quantity-only update path for stock screens.
  /// Keeps sync payload minimal to avoid SQL errors from unrelated nullable fields.
  /// OVERSELL SUPPORT: Allows negative quantities for overselling scenarios.
  ///
  /// Every change is written to the stock ledger as [movementType]
  /// (a manual adjustment unless the caller says otherwise).
  Future<void> updateProductQuantity(
    String id,
    int newQuantity, {
    String movementType = StockMovementType.adjustment,
    String? referenceId,
    String? referenceLabel,
    String? note,
  }) async {
    try {
      await BillingAccessService.instance.ensureCanWrite();
      final userId = _userId;
      final stockBefore = await _productDao.readStock(id, userId);

      // Update local first (allow negative quantities)
      await _productDao.updateProductQuantity(id, newQuantity, userId);

      if (stockBefore != null) {
        await _stockMovements.recordChanges(
          [
            StockChange(
              productId: id,
              productName: stockBefore.name,
              before: stockBefore.quantity,
              after: newQuantity,
            ),
          ],
          type: movementType,
          referenceId: referenceId,
          referenceLabel: referenceLabel,
          note: note,
        );
      }

      // If legacy/non-UUID id exists locally, avoid sending invalid SQL to Supabase.
      if (!_uuidV4Like.hasMatch(id)) {
        print('⚠️ Skipping remote sync for non-UUID product id: $id');
        return;
      }

      await _syncService.queueOperation(
        operation: SyncConfig.operationUpdate,
        tableName: 'products',
        recordId: id,
        data: {
          'id': id,
          'user_id': userId,
          'quantity': newQuantity,
          'updated_at': DateTime.now().toIso8601String(),
        },
      );

      if (await _connectivity.checkOnline()) {
        _syncService.syncNow();
      }
    } catch (e) {
      print('Error updating product quantity: $e');
      rethrow;
    }
  }

  /// Moves the product to the recycle bin. The image is removed only when the
  /// product is deleted for good.
  Future<void> deleteProduct(String id) =>
      SoftDeleteService().softDeleteProduct(id);

  Future<void> deleteProductImage(String productId, String imageUrl) async {
    try {
      if (await _connectivity.checkOnline()) {
        await _imageService.deleteProductImage(imageUrl);
      }

      // Update product locally
      final userId = _userId;
      final product = await _productDao.getProductById(productId, userId: userId);
      if (product != null) {
        product.image = null;
        await _productDao.updateProduct(productId, product, userId);

        // Queue update for sync
        final data = product.toMap();
        data['user_id'] = userId;
        data['id'] = productId;
        data['image_url'] = null;

        await _syncService.queueOperation(
          operation: SyncConfig.operationUpdate,
          tableName: 'products',
          recordId: productId,
          data: data,
        );
      }

      if (await _connectivity.checkOnline()) {
        _syncService.syncNow();
      }
    } catch (e) {
      print('Error deleting product image: $e');
      rethrow;
    }
  }

  Future<Product?> getProductById(String id) async {
    final userId = _userId;
    return await _productDao.getProductById(id, userId: userId);
  }

  Future<List<Product>> getOnlineProducts() =>
      _productDao.getOnlineProducts(_userId);

  Future<int> countOnlineProducts() =>
      _productDao.countOnlineProducts(_userId);

  Future<Product?> getProductByBarcode(String barcode) async {
    final userId = _userId;
    return await _productDao.getProductByBarcode(userId, barcode);
  }

  Future<List<Product>> searchProducts(String query) async {
    final userId = _userId;
    return await _productDao.searchProducts(userId, query);
  }

  Future<List<Product>> searchProductsInGroup(String query, String group) async {
    final userId = _userId;
    return await _productDao.searchProductsInGroup(userId, query, group);
  }

  // Product groups
  Future<List<String>> getProductGroups() async {
    final userId = _userId;
    return await _productDao.getProductGroups(userId);
  }

  Stream<List<String>> getProductGroupsStream() {
    final userId = _userId;
    return _productDao.getProductGroupsStream(userId);
  }

  Future<void> addProductGroup(String groupName) async {
    PracticeMode.ensureCanWrite('addProductGroup');
    try {
      final userId = _userId;
      final id = const Uuid().v4();
      final trimmedName = groupName.trim();

      // Add to local DB (includes case-insensitive duplicate check)
      await _productDao.addProductGroup(userId, trimmedName, id);

      // Queue for sync
      await _syncService.queueOperation(
        operation: SyncConfig.operationInsert,
        tableName: 'product_groups',
        recordId: id,
        data: {
          'id': id,
          'name': trimmedName,
          'user_id': userId,
          'created_at': DateTime.now().toIso8601String(),
        },
      );

      if (await _connectivity.checkOnline()) {
        _syncService.syncNow();
      }
    } catch (e) {
      print('Error adding product group: $e');
      rethrow;
    }
  }

  Future<void> deleteProductGroup(String groupName) async {
    try {
      final userId = _userId;
      final ids = await _productDao.deleteProductGroup(userId, groupName);

      // Queue the delete, otherwise the next pull brings the group back.
      for (final id in ids) {
        await _syncService.queueOperation(
          operation: SyncConfig.operationDelete,
          tableName: 'product_groups',
          recordId: id,
          data: {'id': id, 'user_id': userId},
        );
      }

      if (await _connectivity.checkOnline()) {
        _syncService.syncNow();
      }
    } catch (e) {
      print('Error deleting product group: $e');
      rethrow;
    }
  }

  // Locations
  Future<List<String>> getLocations() async {
    final userId = _userId;
    return await _productDao.getLocations(userId);
  }

  /// Validates and refreshes auth session before sync operations
  Future<bool> _ensureAuthSession() async {
    try {
      final session = SupabaseConfig.client.auth.currentSession;

      if (session == null) {
        print('❌ No auth session found');
        return false;
      }

      // Check if token is expired or expiring soon (within 5 minutes)
      final expiresAt = session.expiresAt;
      if (expiresAt != null) {
        final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        final timeUntilExpiry = expiresAt - now;

        if (timeUntilExpiry <= 0) {
          print('❌ JWT token expired, refreshing...');
          await SupabaseConfig.client.auth.refreshSession();
          print('✅ Token refreshed successfully');
        } else if (timeUntilExpiry < 300) { // Less than 5 minutes
          print('⚠️ Token expiring soon, refreshing...');
          await SupabaseConfig.client.auth.refreshSession();
          print('✅ Token refreshed successfully');
        } else {
          print('✅ Auth session valid (expires in ${timeUntilExpiry}s)');
        }
      }

      return true;
    } catch (e) {
      print('❌ Error validating auth session: $e');
      return false;
    }
  }

  // BACKUP: Direct Supabase insert as fallback
  // This ensures products reach Supabase immediately even if sync queue fails
  Future<void> _directSupabaseInsert(Product product, String userId) async {
    // Validate auth session before attempting sync
    final hasValidSession = await _ensureAuthSession();
    if (!hasValidSession) {
      throw Exception('Cannot sync: No valid auth session');
    }
    final data = {
      'id': product.id,
      'name': product.name,
      'cost': product.cost,
      'sale_price': product.salePrice,
      'wholesale_price': product.wholesalePrice,
      'product_group': product.group ?? '',
      'location': product.location,
      'company': product.company,
      'quantity': product.quantity,
      'image_url': product.image,
      'description': product.description,
      'barcode': product.barcode,
      'expiry_date': product.expiryDate?.toIso8601String().split('T')[0],
      'stock_alert_enabled': product.stockAlertEnabled,
      'min_stock_level': product.minStockLevel,
      if (product.sellOnline != null) 'sell_online': product.sellOnline,
      'user_id': userId,
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    };

    await SupabaseConfig.client.from('products').insert(data);
  }

  /// Apply local stock deductions after sale completion
  /// Local-only operation - does not queue for sync
  /// Used to immediately update local cache after server sale
  ///
  /// The deductions are recorded in the stock ledger as a sale.
  Future<void> applyLocalStockDeductions(
    Map<String, int> deductions, {
    String? saleId,
    String? saleNumber,
  }) async {
    PracticeMode.ensureCanWrite('applyLocalStockDeductions');
    final userId = _userId;
    final changes =
        await _productDao.applyLocalStockDeductions(userId, deductions);
    await _stockMovements.recordChanges(
      changes,
      type: StockMovementType.sale,
      referenceId: saleId,
      referenceLabel: saleNumber,
    );
  }

  /// Apply local stock increments after purchase completion
  /// Local-only operation - does not queue for sync
  /// Used to immediately update local cache after server purchase
  ///
  /// The increments are recorded in the stock ledger as a purchase.
  Future<void> applyLocalStockIncrements(
    Map<String, int> increments, {
    String? purchaseId,
    String? purchaseNumber,
  }) async {
    final userId = _userId;
    final changes =
        await _productDao.applyLocalStockIncrements(userId, increments);
    await _stockMovements.recordChanges(
      changes,
      type: StockMovementType.purchase,
      referenceId: purchaseId,
      referenceLabel: purchaseNumber,
    );
  }

  /// Get recent usage map for products (product_id -> last sale timestamp)
  /// Used for sorting products by recently sold in Sales Screen
  Future<Map<String, DateTime>> getProductRecentUsageMap() async {
    final userId = _userId;
    return await _productDao.getProductRecentUsageMap(userId);
  }
}
