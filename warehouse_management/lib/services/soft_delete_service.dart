import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:sqflite/sqflite.dart';

import '../config/database_config.dart';
import '../config/supabase_config.dart';
import '../config/sync_config.dart';
import '../database/dao/customer_dao.dart';
import '../database/dao/customer_transaction_dao.dart';
import '../database/dao/product_dao.dart';
import '../database/dao/purchase_dao.dart';
import '../database/dao/sale_dao.dart';
import '../database/dao/sync_queue_dao.dart';
import '../models/stock_movement.dart';
import '../repositories/product_repository.dart';
import '../services/billing_access_service.dart';
import '../services/image_storage_service.dart';
import '../sync/connectivity_service.dart';
import '../sync/sync_service.dart';

/// What a recycle-bin row is.
enum RecycleEntity { customer, dueTransaction, sale, purchase, product }

/// Thrown when an item cannot be restored before its parent is restored.
class RestoreBlockedException implements Exception {
  const RestoreBlockedException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// One row of the recycle bin.
class RecycleBinItem {
  const RecycleBinItem({
    required this.entity,
    required this.id,
    required this.title,
    required this.deletedAt,
    this.subtitle,
    this.amount,
    this.parentId,
  });

  final RecycleEntity entity;
  final String id;
  final String title;
  final String? subtitle;
  final double? amount;
  final DateTime deletedAt;

  /// The customer of a due transaction.
  final String? parentId;

  /// Whole days left before the row is purged, never below 0.
  int get daysLeft {
    final purgeAt = deletedAt.add(
      const Duration(days: SoftDeleteService.retentionDays),
    );
    final left = purgeAt.difference(DateTime.now().toUtc()).inHours / 24;
    return left <= 0 ? 0 : left.ceil();
  }
}

/// Soft delete, restore and hard delete for customers, due transactions,
/// sales, purchases and products.
///
/// A soft delete stamps `deleted_at`/`deleted_by` and reverses the row's side
/// effects (stock for sales and purchases, customer balance for due
/// transactions). Restore clears the stamp and re-applies them. Rows that
/// were cascaded together share one `deleted_at`, which is how a restore
/// brings back only that batch. Rows older than [retentionDays] are purged.
class SoftDeleteService {
  SoftDeleteService._internal();
  static final SoftDeleteService _instance = SoftDeleteService._internal();
  factory SoftDeleteService() => _instance;

  static const int retentionDays = 30;

  final SyncService _syncService = SyncService();
  final SyncQueueDao _queueDao = SyncQueueDao();
  final ConnectivityService _connectivity = ConnectivityService();
  final ProductRepository _productRepository = ProductRepository();
  final CustomerDao _customerDao = CustomerDao();
  final CustomerTransactionDao _transactionDao = CustomerTransactionDao();
  final ProductDao _productDao = ProductDao();
  final SaleDao _saleDao = SaleDao();
  final PurchaseDao _purchaseDao = PurchaseDao();

  Database get _db => DatabaseConfig.database;

  String get _userId {
    final user = SupabaseConfig.client.auth.currentUser;
    if (user == null) {
      throw Exception('No authenticated user. Please login first.');
    }
    return user.id;
  }

  static String _nowStamp() => DateTime.now().toUtc().toIso8601String();

  // ==========================================================================
  // Soft delete
  // ==========================================================================

  Future<void> softDeleteSale(String saleId) async {
    await BillingAccessService.instance.ensureCanWrite();
    final userId = _userId;
    final stamp = _nowStamp();
    final sale = await _row('sales', saleId);
    if (sale == null || sale['deleted_at'] != null) return;

    await _setDeleted('sales', saleId, userId, stamp, userId);
    final customers = await _setLinkedTransactions(
      saleId,
      userId,
      deletedAt: stamp,
      deletedBy: userId,
    );
    // Sold goods go back into stock.
    await _applyItemStock(
      itemsTable: 'sale_items',
      parentColumn: 'sale_id',
      parentId: saleId,
      userId: userId,
      sign: 1,
      label: sale['sale_number'] as String?,
      note: 'বিক্রি মুছে ফেলা হয়েছে',
    );
    await _recomputeDues(customers, userId);
    await _saleDao.notifySalesChanged(userId);
    await _finish();
  }

  Future<void> softDeletePurchase(String purchaseId) async {
    await BillingAccessService.instance.ensureCanWrite();
    final userId = _userId;
    final stamp = _nowStamp();
    final purchase = await _row('purchases', purchaseId);
    if (purchase == null || purchase['deleted_at'] != null) return;

    await _setDeleted('purchases', purchaseId, userId, stamp, userId);
    final customers = await _setLinkedTransactions(
      purchaseId,
      userId,
      deletedAt: stamp,
      deletedBy: userId,
    );
    // Bought goods come back out of stock.
    await _applyItemStock(
      itemsTable: 'purchase_items',
      parentColumn: 'purchase_id',
      parentId: purchaseId,
      userId: userId,
      sign: -1,
      label: purchase['purchase_number'] as String?,
      note: 'কেনা মুছে ফেলা হয়েছে',
    );
    await _recomputeDues(customers, userId);
    await _purchaseDao.notifyPurchasesChanged(userId);
    await _finish();
  }

  Future<void> softDeleteCustomer(String customerId) async {
    await BillingAccessService.instance.ensureCanWrite();
    final userId = _userId;
    final stamp = _nowStamp();
    final customer = await _row('customers', customerId);
    if (customer == null || customer['deleted_at'] != null) return;

    // The customer's live transactions go with it, under the same stamp.
    final txns = await _db.query(
      'customer_transactions',
      columns: ['id'],
      where: 'customer_id = ? AND deleted_at IS NULL',
      whereArgs: [customerId],
    );
    for (final t in txns) {
      await _setDeleted(
          'customer_transactions', t['id'] as String, userId, stamp, userId);
    }
    await _setDeleted('customers', customerId, userId, stamp, userId);
    await _customerDao.notifyCustomersChanged(userId);
    await _transactionDao.notifyTransactionsChanged(customerId);
    await _finish();
  }

  Future<void> softDeleteTransaction(String transactionId) async {
    await BillingAccessService.instance.ensureCanWrite();
    final userId = _userId;
    final txn = await _row('customer_transactions', transactionId);
    if (txn == null || txn['deleted_at'] != null) return;

    await _setDeleted(
        'customer_transactions', transactionId, userId, _nowStamp(), userId);
    final customerId = txn['customer_id'] as String?;
    if (customerId != null) {
      await _recomputeDues({customerId}, userId);
      await _transactionDao.notifyTransactionsChanged(customerId);
    }
    await _finish();
  }

  Future<void> softDeleteProduct(String productId) async {
    await BillingAccessService.instance.ensureCanWrite();
    final userId = _userId;
    final product = await _row('products', productId);
    if (product == null || product['deleted_at'] != null) return;

    await _setDeleted('products', productId, userId, _nowStamp(), userId);
    await _productDao.notifyProductsChanged(userId);
    await _finish();
  }

  // ==========================================================================
  // Restore
  // ==========================================================================

  Future<void> restore(RecycleBinItem item) async {
    switch (item.entity) {
      case RecycleEntity.sale:
        return restoreSale(item.id);
      case RecycleEntity.purchase:
        return restorePurchase(item.id);
      case RecycleEntity.customer:
        return restoreCustomer(item.id);
      case RecycleEntity.dueTransaction:
        return restoreTransaction(item.id);
      case RecycleEntity.product:
        return restoreProduct(item.id);
    }
  }

  Future<void> restoreSale(String saleId) async {
    await BillingAccessService.instance.ensureCanWrite();
    final userId = _userId;
    final sale = await _row('sales', saleId);
    final stamp = sale?['deleted_at'] as String?;
    if (sale == null || stamp == null) return;

    await _setDeleted('sales', saleId, userId, null, null);
    final customers =
        await _setLinkedTransactions(saleId, userId, batchStamp: stamp);
    // The goods leave stock again.
    await _applyItemStock(
      itemsTable: 'sale_items',
      parentColumn: 'sale_id',
      parentId: saleId,
      userId: userId,
      sign: -1,
      label: sale['sale_number'] as String?,
      note: 'বিক্রি ফিরিয়ে আনা হয়েছে',
    );
    await _recomputeDues(customers, userId);
    await _saleDao.notifySalesChanged(userId);
    await _finish();
  }

  Future<void> restorePurchase(String purchaseId) async {
    await BillingAccessService.instance.ensureCanWrite();
    final userId = _userId;
    final purchase = await _row('purchases', purchaseId);
    final stamp = purchase?['deleted_at'] as String?;
    if (purchase == null || stamp == null) return;

    await _setDeleted('purchases', purchaseId, userId, null, null);
    final customers =
        await _setLinkedTransactions(purchaseId, userId, batchStamp: stamp);
    await _applyItemStock(
      itemsTable: 'purchase_items',
      parentColumn: 'purchase_id',
      parentId: purchaseId,
      userId: userId,
      sign: 1,
      label: purchase['purchase_number'] as String?,
      note: 'কেনা ফিরিয়ে আনা হয়েছে',
    );
    await _recomputeDues(customers, userId);
    await _purchaseDao.notifyPurchasesChanged(userId);
    await _finish();
  }

  Future<void> restoreCustomer(String customerId) async {
    await BillingAccessService.instance.ensureCanWrite();
    final userId = _userId;
    final customer = await _row('customers', customerId);
    final stamp = customer?['deleted_at'] as String?;
    if (customer == null || stamp == null) return;

    await _setDeleted('customers', customerId, userId, null, null);
    // Only the transactions deleted together with the customer come back.
    final txns = await _db.query(
      'customer_transactions',
      columns: ['id', 'deleted_at'],
      where: 'customer_id = ? AND deleted_at IS NOT NULL',
      whereArgs: [customerId],
    );
    for (final t in txns) {
      if (!sameInstant(t['deleted_at'] as String?, stamp)) continue;
      await _setDeleted(
          'customer_transactions', t['id'] as String, userId, null, null);
    }
    await _recomputeDues({customerId}, userId);
    await _transactionDao.notifyTransactionsChanged(customerId);
    await _finish();
  }

  Future<void> restoreTransaction(String transactionId) async {
    await BillingAccessService.instance.ensureCanWrite();
    final userId = _userId;
    final txn = await _row('customer_transactions', transactionId);
    if (txn == null || txn['deleted_at'] == null) return;

    final customerId = txn['customer_id'] as String?;
    if (customerId != null) {
      final customer = await _row('customers', customerId);
      if (customer != null && customer['deleted_at'] != null) {
        throw const RestoreBlockedException('আগে গ্রাহক ফিরিয়ে আনুন');
      }
    }

    await _setDeleted('customer_transactions', transactionId, userId, null, null);
    if (customerId != null) {
      await _recomputeDues({customerId}, userId);
      await _transactionDao.notifyTransactionsChanged(customerId);
    }
    await _finish();
  }

  Future<void> restoreProduct(String productId) async {
    await BillingAccessService.instance.ensureCanWrite();
    final userId = _userId;
    final product = await _row('products', productId);
    if (product == null || product['deleted_at'] == null) return;

    await _setDeleted('products', productId, userId, null, null);
    await _productDao.notifyProductsChanged(userId);
    await _finish();
  }

  // ==========================================================================
  // Hard delete
  // ==========================================================================

  /// Deletes an item in the recycle bin for good. Its side effects were
  /// already reversed by the soft delete.
  Future<void> hardDelete(RecycleBinItem item) async {
    await BillingAccessService.instance.ensureCanWrite();
    final userId = _userId;
    await _hardDelete(item.entity, item.id, userId);
    await _notifyAll(userId, customerId: item.parentId);
    await _finish();
  }

  Future<void> _hardDelete(
    RecycleEntity entity,
    String id,
    String userId,
  ) async {
    switch (entity) {
      case RecycleEntity.sale:
      case RecycleEntity.purchase:
        final table = entity == RecycleEntity.sale ? 'sales' : 'purchases';
        final row = await _row(table, id);
        final stamp = row?['deleted_at'] as String?;
        if (stamp != null) {
          final linked = await _db.query(
            'customer_transactions',
            columns: ['id', 'deleted_at'],
            where: '(sale_id = ? OR reference_id = ?) AND deleted_at IS NOT NULL',
            whereArgs: [id, id],
          );
          for (final t in linked) {
            if (!sameInstant(t['deleted_at'] as String?, stamp)) continue;
            await _deleteRow('customer_transactions', t['id'] as String, userId);
          }
        }
        // Local cascade removes the items; the server cascades too.
        await _deleteRow(table, id, userId);
        break;
      case RecycleEntity.customer:
        final txns = await _db.query(
          'customer_transactions',
          columns: ['id'],
          where: 'customer_id = ?',
          whereArgs: [id],
        );
        for (final t in txns) {
          await _queueDao.removeOperationsForRecord(
              'customer_transactions', t['id'] as String);
        }
        // Local and server cascades remove the transactions.
        await _deleteRow('customers', id, userId);
        break;
      case RecycleEntity.dueTransaction:
        await _deleteRow('customer_transactions', id, userId);
        break;
      case RecycleEntity.product:
        final row = await _row('products', id);
        await _deleteRow('products', id, userId);
        final imageUrl = row?['image_url'] as String?;
        if (imageUrl != null &&
            imageUrl.isNotEmpty &&
            await _connectivity.checkOnline()) {
          ImageStorageService().deleteProductImage(imageUrl).catchError((e) {
            print('Warning: Could not delete product image: $e');
          });
        }
        break;
    }
  }

  // ==========================================================================
  // Listing and purge
  // ==========================================================================

  Future<List<RecycleBinItem>> listDeleted(RecycleEntity entity) async {
    final userId = _userId;
    switch (entity) {
      case RecycleEntity.customer:
        final rows = await _db.query(
          'customers',
          where: 'user_id = ? AND deleted_at IS NOT NULL',
          whereArgs: [userId],
          orderBy: 'deleted_at DESC',
        );
        return rows
            .map((r) => _item(
                  r,
                  RecycleEntity.customer,
                  title: (r['name'] as String?) ?? '',
                  subtitle: r['phone'] as String?,
                  amount: (r['total_due'] as num?)?.toDouble(),
                ))
            .toList();
      case RecycleEntity.dueTransaction:
        // Transactions that went with their customer are restored with it,
        // so only those deleted on their own are listed.
        final rows = await _db.rawQuery('''
          SELECT ct.*, c.name AS customer_name,
                 c.deleted_at AS customer_deleted_at
          FROM customer_transactions ct
          LEFT JOIN customers c ON c.id = ct.customer_id
          WHERE ct.user_id = ? AND ct.deleted_at IS NOT NULL
          ORDER BY ct.deleted_at DESC
        ''', [userId]);
        return rows
            .where((r) => !sameInstant(
                  r['customer_deleted_at'] as String?,
                  r['deleted_at'] as String?,
                ))
            .map((r) => _item(
                  r,
                  RecycleEntity.dueTransaction,
                  title: (r['customer_name'] as String?) ?? '',
                  subtitle: (r['transaction_type'] as String?) == 'RECEIVED'
                      ? 'জমা'
                      : 'বাকি',
                  amount: (r['amount'] as num?)?.toDouble(),
                  parentId: r['customer_id'] as String?,
                ))
            .toList();
      case RecycleEntity.sale:
        final rows = await _db.query(
          'sales',
          where: 'user_id = ? AND deleted_at IS NOT NULL',
          whereArgs: [userId],
          orderBy: 'deleted_at DESC',
        );
        return rows
            .map((r) => _item(
                  r,
                  RecycleEntity.sale,
                  title: (r['customer_name'] as String?) ?? '',
                  subtitle: r['sale_number'] as String?,
                  amount: (r['total_amount'] as num?)?.toDouble(),
                ))
            .toList();
      case RecycleEntity.purchase:
        final rows = await _db.query(
          'purchases',
          where: 'user_id = ? AND deleted_at IS NOT NULL',
          whereArgs: [userId],
          orderBy: 'deleted_at DESC',
        );
        return rows
            .map((r) => _item(
                  r,
                  RecycleEntity.purchase,
                  title: (r['supplier_name'] as String?) ?? '',
                  subtitle: r['purchase_number'] as String?,
                  amount: (r['total_amount'] as num?)?.toDouble(),
                ))
            .toList();
      case RecycleEntity.product:
        final rows = await _db.query(
          'products',
          where: 'user_id = ? AND deleted_at IS NOT NULL',
          whereArgs: [userId],
          orderBy: 'deleted_at DESC',
        );
        return rows
            .map((r) => _item(
                  r,
                  RecycleEntity.product,
                  title: (r['name'] as String?) ?? '',
                  subtitle: r['product_group'] as String?,
                  amount: (r['sale_price'] as num?)?.toDouble(),
                ))
            .toList();
    }
  }

  /// Hard-deletes every row of the current user that has been in the recycle
  /// bin longer than [retentionDays]. Runs locally even when offline; the
  /// deletes reach the server through the sync queue, and the server purges
  /// its own expired rows through `purge_soft_deleted`.
  Future<int> purgeExpired() async {
    final user = SupabaseConfig.client.auth.currentUser;
    if (user == null) return 0;
    final userId = user.id;
    final cutoff = DateTime.now()
        .toUtc()
        .subtract(const Duration(days: retentionDays))
        .toIso8601String();

    var purged = 0;
    // Children first, so a parent's cascade never hides a queued delete.
    const order = [
      ('customer_transactions', RecycleEntity.dueTransaction),
      ('sales', RecycleEntity.sale),
      ('purchases', RecycleEntity.purchase),
      ('customers', RecycleEntity.customer),
      ('products', RecycleEntity.product),
    ];
    for (final (table, entity) in order) {
      final rows = await _db.query(
        table,
        columns: ['id'],
        where: 'user_id = ? AND deleted_at IS NOT NULL AND deleted_at < ?',
        whereArgs: [userId, cutoff],
      );
      for (final r in rows) {
        await _hardDelete(entity, r['id'] as String, userId);
        purged++;
      }
    }
    if (purged > 0) {
      await _notifyAll(userId);
    }

    if (await _connectivity.checkOnline()) {
      try {
        await SupabaseConfig.client.rpc('purge_soft_deleted');
      } catch (e) {
        // The server migration may not be applied yet.
        print('ℹ️ [SoftDeleteService] purge_soft_deleted unavailable: $e');
      }
    }
    return purged;
  }

  // ==========================================================================
  // Helpers
  // ==========================================================================

  /// Whether two `deleted_at` values name the same moment. The server and
  /// the device format timestamps differently, so text equality is not
  /// enough to recognise rows deleted in one batch.
  @visibleForTesting
  static bool sameInstant(String? a, String? b) {
    if (a == null || b == null) return false;
    final x = DateTime.tryParse(a);
    final y = DateTime.tryParse(b);
    if (x == null || y == null) return a == b;
    return x.difference(y).inMilliseconds.abs() < 1000;
  }

  RecycleBinItem _item(
    Map<String, Object?> row,
    RecycleEntity entity, {
    required String title,
    String? subtitle,
    double? amount,
    String? parentId,
  }) {
    final raw = row['deleted_at'] as String;
    return RecycleBinItem(
      entity: entity,
      id: row['id'] as String,
      title: title,
      subtitle: subtitle,
      amount: amount,
      deletedAt: (DateTime.tryParse(raw) ?? DateTime.now()).toUtc(),
      parentId: parentId,
    );
  }

  Future<Map<String, Object?>?> _row(String table, String id) async {
    final rows =
        await _db.query(table, where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  /// Stamps (or with null clears) the soft-delete columns of one row and
  /// queues the change for sync.
  Future<void> _setDeleted(
    String table,
    String id,
    String userId,
    String? deletedAt,
    String? deletedBy,
  ) async {
    final now = DateTime.now().toIso8601String();
    await _db.update(
      table,
      {
        'deleted_at': deletedAt,
        'deleted_by': deletedBy,
        'updated_at': now,
        'is_synced': 0,
        'last_synced_at': null,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    await _syncService.queueOperation(
      operation: SyncConfig.operationUpdate,
      tableName: table,
      recordId: id,
      data: {
        'id': id,
        'user_id': userId,
        'deleted_at': deletedAt,
        'deleted_by': deletedBy,
        'updated_at': now,
      },
    );
  }

  /// Soft-deletes (with [deletedAt]) or restores (the batch stamped
  /// [batchStamp]) the due transactions linked to a sale or purchase.
  /// Returns the customers whose balance must be recomputed.
  Future<Set<String>> _setLinkedTransactions(
    String parentId,
    String userId, {
    String? deletedAt,
    String? deletedBy,
    String? batchStamp,
  }) async {
    final restoring = batchStamp != null;
    final rows = await _db.query(
      'customer_transactions',
      columns: ['id', 'customer_id', 'deleted_at'],
      where: restoring
          ? '(sale_id = ? OR reference_id = ?) AND deleted_at IS NOT NULL'
          : '(sale_id = ? OR reference_id = ?) AND deleted_at IS NULL',
      whereArgs: [parentId, parentId],
    );
    final customers = <String>{};
    for (final r in rows) {
      if (restoring && !sameInstant(r['deleted_at'] as String?, batchStamp)) {
        continue;
      }
      await _setDeleted(
        'customer_transactions',
        r['id'] as String,
        userId,
        restoring ? null : deletedAt,
        restoring ? null : deletedBy,
      );
      final customerId = r['customer_id'] as String?;
      if (customerId != null) customers.add(customerId);
    }
    return customers;
  }

  /// Moves stock by [sign] × each item's quantity and records it in the
  /// stock ledger. Items without a product id are matched by name.
  Future<void> _applyItemStock({
    required String itemsTable,
    required String parentColumn,
    required String parentId,
    required String userId,
    required int sign,
    String? label,
    String? note,
  }) async {
    final items = await _db.query(
      itemsTable,
      columns: ['product_id', 'product_name', 'quantity'],
      where: '$parentColumn = ?',
      whereArgs: [parentId],
    );
    // Merge lines per product so each product gets one ledger row.
    final deltas = <String, int>{};
    for (final item in items) {
      final qty = (item['quantity'] as num?)?.toInt() ?? 0;
      if (qty == 0) continue;
      var productId = item['product_id'] as String?;
      if (productId == null || productId.isEmpty) {
        final match = await _db.query(
          'products',
          columns: ['id'],
          where: 'user_id = ? AND name = ?',
          whereArgs: [userId, item['product_name']],
          limit: 1,
        );
        if (match.isEmpty) continue;
        productId = match.first['id'] as String;
      }
      deltas[productId] = (deltas[productId] ?? 0) + sign * qty;
    }
    for (final entry in deltas.entries) {
      final current = await _productDao.readStock(entry.key, userId);
      if (current == null) continue;
      await _productRepository.updateProductQuantity(
        entry.key,
        current.quantity + entry.value,
        movementType: StockMovementType.recycleBin,
        referenceId: parentId,
        referenceLabel: label,
        note: note,
      );
    }
  }

  /// Recomputes each customer's balance from its live transactions and
  /// queues the customer for sync.
  Future<void> _recomputeDues(Set<String> customerIds, String userId) async {
    for (final customerId in customerIds) {
      final due = await _transactionDao.calculateTotalDue(customerId);
      await _customerDao.updateCustomerTotalDue(customerId, due, userId);
      final customer = await _customerDao.getCustomerById(customerId);
      if (customer == null) continue;
      final data = customer.toMap();
      data['id'] = customerId;
      data['user_id'] = userId;
      await _syncService.queueOperation(
        operation: SyncConfig.operationUpdate,
        tableName: 'customers',
        recordId: customerId,
        data: data,
      );
    }
  }

  /// Deletes one row locally and queues a sync DELETE in place of any
  /// pending change of it.
  Future<void> _deleteRow(String table, String id, String userId) async {
    await _db.delete(table, where: 'id = ?', whereArgs: [id]);
    await _queueDao.removeOperationsForRecord(table, id);
    await _syncService.queueOperation(
      operation: SyncConfig.operationDelete,
      tableName: table,
      recordId: id,
      data: {'id': id, 'user_id': userId},
    );
  }

  Future<void> _notifyAll(String userId, {String? customerId}) async {
    await _customerDao.notifyCustomersChanged(userId);
    await _productDao.notifyProductsChanged(userId);
    await _saleDao.notifySalesChanged(userId);
    await _purchaseDao.notifyPurchasesChanged(userId);
    if (customerId != null) {
      await _transactionDao.notifyTransactionsChanged(customerId);
    }
  }

  Future<void> _finish() async {
    _syncService.notifyDashboardRefreshFromRealtime();
    if (await _connectivity.checkOnline()) {
      _syncService.syncNow();
    }
  }
}
