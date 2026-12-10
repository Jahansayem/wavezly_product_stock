class SyncConfig {
  // Sync timing
  static const int syncIntervalMinutes = 5;
  static const int syncIntervalMilliseconds = syncIntervalMinutes * 60 * 1000;

  // Batch processing
  static const int batchSize = 50;
  static const int maxRetries = 3;

  // Retry backoff (exponential)
  static const int initialRetryDelaySeconds = 60; // 1 minute
  static const int maxRetryDelaySeconds = 900; // 15 minutes

  // Sync operations
  static const String operationInsert = 'INSERT';
  static const String operationUpdate = 'UPDATE';
  static const String operationDelete = 'DELETE';

  // Sync status
  static const String statusPending = 'pending';
  static const String statusProcessing = 'processing';
  static const String statusCompleted = 'completed';
  static const String statusFailed = 'failed';

  // Tables to sync (order matters: headers before items)
  static const List<String> syncTables = [
    'products',
    'stock_movements',
    'product_groups',
    'locations',
    'customers',
    'customer_transactions',
    'purchases',
    'purchase_items',
    'sales',
    'sale_items',
    'warranties',
    'payment_qr',
    'cashbox_transactions',
    'expense_categories',
    'expenses',
  ];

  /// Synced tables whose server rows carry `business_id` (the shop they
  /// belong to) and `reset_at` (set by অ্যাপ রিসেট). Child tables
  /// (sale_items, purchase_items) follow their parent instead.
  static const List<String> businessScopedTables = [
    'products',
    'stock_movements',
    'product_groups',
    'locations',
    'customers',
    'customer_transactions',
    'purchases',
    'sales',
    'warranties',
    'payment_qr',
    'cashbox_transactions',
    'expense_categories',
    'expenses',
  ];

  /// Server-only columns that the local SQLite tables do not have.
  static const List<String> serverOnlyColumns = ['business_id', 'reset_at'];

  // Retry delay calculation (exponential backoff)
  static int getRetryDelay(int retryCount) {
    final delay = initialRetryDelaySeconds * (1 << retryCount); // 2^retryCount
    return delay > maxRetryDelaySeconds ? maxRetryDelaySeconds : delay;
  }
}
