import 'package:wavezly/services/business_profile_service.dart';
import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:wavezly/config/database_config.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/services/customer_service.dart';
import 'package:wavezly/services/expense_service.dart';
import 'package:wavezly/sync/sync_service.dart';

class DashboardSummary {
  final double balance;
  final double todaySales;
  final double monthSales;
  final double todayExpenses;
  final double monthExpenses;
  /// বাকি দিয়েছি: credit given to customers (to receive).
  final double duesGiven;

  /// বাকি নিয়েছি: credit taken from suppliers (to give).
  final double duesTaken;
  final int stockCount;
  final String? lastBackupTime;
  final String? shopName;

  DashboardSummary({
    required this.balance,
    required this.todaySales,
    required this.monthSales,
    required this.todayExpenses,
    required this.monthExpenses,
    required this.duesGiven,
    this.duesTaken = 0,
    required this.stockCount,
    this.lastBackupTime,
    this.shopName,
  });
}

class DashboardService {
  static const String _dashboardCacheKey = 'dashboard_cache';
  static const String _shopNameKey = 'shop_name';
  static const String _lastBackupTimeKey = 'last_successful_backup_at';

  final _supabase = SupabaseConfig.client;
  final _customerService = CustomerService();

  /// Local summary (instant, no network). Saves it to the persistent cache.
  /// Call [refreshFromServer] afterwards to pull the latest server data.
  Future<DashboardSummary> getSummaryOfflineFirst() async {
    final localSummary = await getSummaryLocal();
    await _saveCachedSummary(localSummary);
    return localSummary;
  }

  /// Get summary from local SQLite database (instant)
  Future<DashboardSummary> getSummaryLocal() async {
    final db = DatabaseConfig.database;
    final userId = _supabase.auth.currentUser?.id;

    if (userId == null) {
      return _emptySummary();
    }

    try {
      final now = DateTime.now();
      final startOfDay = DateTime(now.year, now.month, now.day);
      final startOfMonth = DateTime(now.year, now.month, 1);
      final lastBackupTime = await getLastBackupTime();

      // Query 1: Today's sales (single aggregate query)
      final todaySalesResult = await db.rawQuery('''
        SELECT COALESCE(SUM(total_amount), 0) as total
        FROM sales
        WHERE user_id = ?
        AND deleted_at IS NULL
        AND created_at >= ?
      ''', [userId, startOfDay.toIso8601String()]);
      final todaySales = (todaySalesResult.first['total'] as num).toDouble();

      // Query 2: Month's sales
      final monthSalesResult = await db.rawQuery('''
        SELECT COALESCE(SUM(total_amount), 0) as total
        FROM sales
        WHERE user_id = ?
        AND deleted_at IS NULL
        AND created_at >= ?
      ''', [userId, startOfMonth.toIso8601String()]);
      final monthSales = (monthSalesResult.first['total'] as num).toDouble();

      // Dues: same source as the Due ledger screen (customers.total_due).
      // toReceive = পাবো (credit given to customers), toGive = দিবো.
      final customerSummary = await _customerService.getSummary();
      final toReceive = customerSummary['toReceive'] ?? 0.0;
      final toGive = customerSummary['toGive'] ?? 0.0;
      final balance = toReceive - toGive;

      // Stock: total quantity, same as "মোট মজুদ" on the Stock screen.
      final stockCountResult = await db.rawQuery('''
        SELECT COALESCE(SUM(COALESCE(quantity, 0)), 0) as total
        FROM products
        WHERE user_id = ? AND deleted_at IS NULL
      ''', [userId]);
      final stockCount = (stockCountResult.first['total'] as num).round();

      // Query 5: Shop name from app_settings
      final shopNameResult = await db.query(
        'app_settings',
        columns: ['value'],
        where: 'key = ?',
        whereArgs: [_shopNameKey],
        limit: 1,
      );
      final shopName = shopNameResult.isNotEmpty
          ? shopNameResult.first['value'] as String?
          : null;

      // Expenses: same local source as the expense screen.
      final todayExpenses = await _getTodayExpenses();
      final monthExpenses = await _getMonthExpenses();

      return DashboardSummary(
        balance: balance,
        todaySales: todaySales,
        monthSales: monthSales,
        todayExpenses: todayExpenses,
        monthExpenses: monthExpenses,
        duesGiven: toReceive,
        duesTaken: toGive,
        stockCount: stockCount,
        shopName: shopName,
        lastBackupTime: lastBackupTime,
      );
    } catch (e) {
      print('Error getting local summary: $e');
      rethrow;
    }
  }

  /// Pull the latest data from the server into local SQLite, then recompute
  /// the summary with the same queries as [getSummaryLocal]. Requires network;
  /// when the pull cannot run the local figures are returned unchanged.
  Future<DashboardSummary> refreshFromServer() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) {
      return _emptySummary();
    }

    try {
      final shopName = await BusinessProfileService.instance
          .fetchActiveShopName()
          .timeout(const Duration(seconds: 10));
      if (shopName != null) {
        await _cacheShopName(shopName);
      }
    } catch (e) {
      print('Failed to fetch shop name: $e');
    }

    try {
      await SyncService().syncAll().timeout(const Duration(seconds: 30));
    } catch (e) {
      print('Dashboard sync failed: $e');
    }

    final summary = await getSummaryLocal();
    await _saveCachedSummary(summary);
    return summary;
  }

  Future<double> _getTodayExpenses() async {
    try {
      final expenseService = ExpenseService();
      final today = DateTime.now();
      final startOfDay = DateTime(today.year, today.month, today.day);
      final endOfDay = startOfDay.add(const Duration(days: 1));
      return await expenseService.getTotalExpenses(startOfDay, endOfDay);
    } catch (e) {
      return 0.0;
    }
  }

  Future<double> _getMonthExpenses() async {
    try {
      final expenseService = ExpenseService();
      return await expenseService.getCurrentMonthTotal();
    } catch (e) {
      return 0.0;
    }
  }

  /// Cache shop name in local database for offline access
  Future<void> _cacheShopName(String shopName) async {
    try {
      final db = DatabaseConfig.database;
      await db.insert(
        'app_settings',
        {'key': _shopNameKey, 'value': shopName},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      print('Failed to cache shop name: $e');
    }
  }

  Future<String?> getLastBackupTime() async {
    try {
      final db = DatabaseConfig.database;
      final result = await db.query(
        'app_settings',
        columns: ['value'],
        where: 'key = ?',
        whereArgs: [_lastBackupTimeKey],
        limit: 1,
      );

      if (result.isEmpty) return null;
      return result.first['value'] as String?;
    } catch (e) {
      print('Failed to get last backup time: $e');
      return null;
    }
  }

  Future<void> saveLastBackupTime(DateTime timestamp) async {
    try {
      final db = DatabaseConfig.database;
      final isoTimestamp = timestamp.toIso8601String();
      await db.insert(
        'app_settings',
        {
          'key': _lastBackupTimeKey,
          'value': isoTimestamp,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      final cachedSummary = await getCachedSummary();
      if (cachedSummary != null) {
        await _saveCachedSummary(
          DashboardSummary(
            balance: cachedSummary.balance,
            todaySales: cachedSummary.todaySales,
            monthSales: cachedSummary.monthSales,
            todayExpenses: cachedSummary.todayExpenses,
            monthExpenses: cachedSummary.monthExpenses,
            duesGiven: cachedSummary.duesGiven,
            duesTaken: cachedSummary.duesTaken,
            stockCount: cachedSummary.stockCount,
            lastBackupTime: isoTimestamp,
            shopName: cachedSummary.shopName,
          ),
        );
      }
    } catch (e) {
      print('Failed to save last backup time: $e');
    }
  }

  /// Get cached dashboard summary from persistent store (instant load)
  /// Returns null if no cache exists or cache is invalid
  Future<DashboardSummary?> getCachedSummary() async {
    try {
      final db = DatabaseConfig.database;
      final result = await db.query(
        'app_settings',
        where: 'key = ?',
        whereArgs: [_dashboardCacheKey],
        limit: 1,
      );

      if (result.isEmpty) return null;

      final cacheJson = result.first['value'] as String?;
      if (cacheJson == null) return null;

      final cacheData = json.decode(cacheJson) as Map<String, dynamic>;

      // Check if cache is older than 24 hours
      final cachedAt = DateTime.tryParse(cacheData['cachedAt'] ?? '');
      if (cachedAt != null) {
        final age = DateTime.now().difference(cachedAt);
        if (age.inHours > 24) {
          // Cache too old, return null
          return null;
        }
      }

      return DashboardSummary(
        balance: (cacheData['balance'] as num?)?.toDouble() ?? 0.0,
        todaySales: (cacheData['todaySales'] as num?)?.toDouble() ?? 0.0,
        monthSales: (cacheData['monthSales'] as num?)?.toDouble() ?? 0.0,
        todayExpenses: (cacheData['todayExpenses'] as num?)?.toDouble() ?? 0.0,
        monthExpenses: (cacheData['monthExpenses'] as num?)?.toDouble() ?? 0.0,
        duesGiven: (cacheData['duesGiven'] as num?)?.toDouble() ?? 0.0,
        duesTaken: (cacheData['duesTaken'] as num?)?.toDouble() ?? 0.0,
        stockCount: (cacheData['stockCount'] as num?)?.toInt() ?? 0,
        shopName: cacheData['shopName'] as String?,
        lastBackupTime: cacheData['lastBackupTime'] as String?,
      );
    } catch (e) {
      print('Failed to get cached summary: $e');
      return null;
    }
  }

  /// Save dashboard summary to persistent cache for instant future loads
  Future<void> _saveCachedSummary(DashboardSummary summary) async {
    try {
      final db = DatabaseConfig.database;
      final cacheData = {
        'balance': summary.balance,
        'todaySales': summary.todaySales,
        'monthSales': summary.monthSales,
        'todayExpenses': summary.todayExpenses,
        'monthExpenses': summary.monthExpenses,
        'duesGiven': summary.duesGiven,
        'duesTaken': summary.duesTaken,
        'stockCount': summary.stockCount,
        'shopName': summary.shopName,
        'lastBackupTime': summary.lastBackupTime,
        'cachedAt': DateTime.now().toIso8601String(),
      };

      await db.insert(
        'app_settings',
        {'key': _dashboardCacheKey, 'value': json.encode(cacheData)},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      print('Failed to save cached summary: $e');
    }
  }

  /// Get summary - Compatibility wrapper (uses offline-first by default)
  Future<DashboardSummary> getSummary() async {
    return await getSummaryOfflineFirst();
  }

  /// Fast local-only summary: tries cache first, then local DB, never remote.
  /// Never throws - returns empty summary on error.
  /// Use for bootstrap/instant render scenarios.
  Future<DashboardSummary> getSummaryLocalOrCached() async {
    try {
      // Priority 1: Try persistent cache (instant)
      final cached = await getCachedSummary();
      if (cached != null) {
        return cached;
      }

      // Priority 2: Try local DB (fast, no network)
      final local = await getSummaryLocal();
      return local;
    } catch (e) {
      print('getSummaryLocalOrCached error: $e');
      // Never throw - return empty summary
      return _emptySummary();
    }
  }

  /// Return empty summary for unauthenticated state
  DashboardSummary _emptySummary() {
    return DashboardSummary(
      balance: 0.0,
      todaySales: 0.0,
      monthSales: 0.0,
      todayExpenses: 0.0,
      monthExpenses: 0.0,
      duesGiven: 0.0,
      stockCount: 0,
      shopName: null,
      lastBackupTime: null,
    );
  }
}
