import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:wavezly/config/database_config.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/sync/connectivity_service.dart';

class ReportDateRange {
  const ReportDateRange({
    this.start,
    this.endExclusive,
  });

  final DateTime? start;
  final DateTime? endExclusive;

  bool contains(DateTime? date) {
    if (date == null) return start == null && endExclusive == null;
    final day = DateTime(date.year, date.month, date.day);
    if (start != null && day.isBefore(start!)) return false;
    if (endExclusive != null && !day.isBefore(endExclusive!)) return false;
    return true;
  }
}

/// One row of the cash-flow table: নগদ / বাকি / মোট.
class CashFlowRow {
  const CashFlowRow({
    required this.label,
    required this.cash,
    this.due = 0,
    required this.isIncome,
  });

  final String label;
  final double cash;
  final double due;
  final bool isIncome;

  double get total => cash + due;

  /// "নগদ বেচা (কাস্টমার বাকি বাদে)" → title "নগদ বেচা",
  /// caption "(কাস্টমার বাকি বাদে)". Labels without brackets have no caption.
  ({String title, String? caption}) get labelParts {
    final i = label.indexOf(' (');
    if (i < 0) return (title: label, caption: null);
    return (title: label.substring(0, i), caption: label.substring(i + 1));
  }
}

/// Part of a sale that is still owed (0..1): 0 when paid, otherwise
/// (total − cash received) / total.
double saleDueShare(String? paymentStatus, double total, double received) {
  if ((paymentStatus ?? 'paid').toLowerCase() == 'paid') return 0;
  if (total <= 0) return 0;
  final due = total - received;
  if (due <= 0) return 0;
  return due >= total ? 1 : due / total;
}

class BusinessReportSummary {
  const BusinessReportSummary({
    required this.cashSales,
    required this.dueSales,
    required this.customerDueReceived,
    required this.otherIncome,
    required this.cashPurchases,
    required this.duePurchases,
    required this.supplierDuePaid,
    required this.otherExpense,
    required this.productProfit,
    this.productDueProfit = 0,
  });

  final double cashSales;
  final double dueSales;
  final double customerDueReceived;
  final double otherIncome;
  final double cashPurchases;
  final double duePurchases;
  final double supplierDuePaid;
  final double otherExpense;
  final double productProfit;

  /// Share of [productProfit] from the unpaid part of sales (each sale's
  /// profit × its due share).
  final double productDueProfit;

  /// Share of [productProfit] already received in cash; with
  /// [productDueProfit] it adds up to [productProfit].
  double get productCashProfit => productProfit - productDueProfit;

  /// (cash sale + due collected + other income)
  /// - (cash purchase + supplier due paid + other expense)
  double get grandBalance =>
      cashSales +
      customerDueReceived +
      otherIncome -
      cashPurchases -
      supplierDuePaid -
      otherExpense;

  List<CashFlowRow> get rows => [
        CashFlowRow(
          label: 'নগদ বেচা (কাস্টমার বাকি বাদে)',
          cash: cashSales,
          due: dueSales,
          isIncome: true,
        ),
        CashFlowRow(
          label: 'কাস্টমার থেকে বাকির টাকা পেয়েছেন',
          cash: customerDueReceived,
          isIncome: true,
        ),
        CashFlowRow(
          label: 'অন্যান্য আয়',
          cash: otherIncome,
          isIncome: true,
        ),
        CashFlowRow(
          label: 'নগদ কেনা (সাপ্লায়ার বাকি বাদে)',
          cash: cashPurchases,
          due: duePurchases,
          isIncome: false,
        ),
        CashFlowRow(
          label: 'সাপ্লায়ারকে বাকির টাকা দিয়েছেন',
          cash: supplierDuePaid,
          isIncome: false,
        ),
        CashFlowRow(
          label: 'অন্যান্য খরচ',
          cash: otherExpense,
          isIncome: false,
        ),
      ];

  bool get isEmpty =>
      cashSales == 0 &&
      dueSales == 0 &&
      customerDueReceived == 0 &&
      otherIncome == 0 &&
      cashPurchases == 0 &&
      duePurchases == 0 &&
      supplierDuePaid == 0 &&
      otherExpense == 0 &&
      productProfit == 0;

  static const empty = BusinessReportSummary(
    cashSales: 0,
    dueSales: 0,
    customerDueReceived: 0,
    otherIncome: 0,
    cashPurchases: 0,
    duePurchases: 0,
    supplierDuePaid: 0,
    otherExpense: 0,
    productProfit: 0,
  );
}

class TopCustomerEntry {
  const TopCustomerEntry({
    required this.name,
    this.phone,
    required this.saleCount,
    required this.totalAmount,
  });

  final String name;
  final String? phone;
  final int saleCount;
  final double totalAmount;
}

class ProfitLossReport {
  const ProfitLossReport({
    required this.salesRevenue,
    required this.costOfGoods,
    required this.returnedProfit,
    required this.otherIncome,
    required this.expenses,
  });

  final double salesRevenue;
  final double costOfGoods;
  final double returnedProfit;
  final double otherIncome;
  final double expenses;

  double get grossProfit => salesRevenue - costOfGoods - returnedProfit;
  double get netProfit => grossProfit + otherIncome - expenses;

  static const empty = ProfitLossReport(
    salesRevenue: 0,
    costOfGoods: 0,
    returnedProfit: 0,
    otherIncome: 0,
    expenses: 0,
  );
}

class SupplierReportEntry {
  const SupplierReportEntry({
    required this.name,
    this.phone,
    required this.purchaseTotal,
    required this.paidAtPurchase,
    required this.duePaid,
    required this.currentDue,
  });

  final String name;
  final String? phone;
  final double purchaseTotal;
  final double paidAtPurchase;
  final double duePaid;
  final double currentDue;
}

class SaleReturnEntry {
  const SaleReturnEntry({
    required this.id,
    this.saleNumber,
    this.customerName,
    required this.amount,
    required this.returnDate,
    this.note,
    required this.itemCount,
  });

  final String id;
  final String? saleNumber;
  final String? customerName;
  final double amount;
  final DateTime returnDate;
  final String? note;
  final int itemCount;
}

/// Report queries. Every query reads the local SQLite cache first; when
/// SQLite fails or has no data for the period and the device is online,
/// the same figures are aggregated from Supabase.
class ReportsService {
  ReportsService({ConnectivityService? connectivity})
      : _connectivity = connectivity ?? ConnectivityService();

  final ConnectivityService _connectivity;

  String? get _userId {
    final id = SupabaseConfig.client.auth.currentUser?.id;
    if (id == null || id.isEmpty) return null;
    return id;
  }

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  Future<BusinessReportSummary> getBusinessSummary(
    ReportDateRange range,
  ) async {
    final userId = _userId;
    if (userId == null) return BusinessReportSummary.empty;
    return _withFallback(
      local: () => _localBusinessSummary(userId, range),
      remote: () => _remoteBusinessSummary(userId, range),
      isEmpty: (s) => s.isEmpty,
      emptyValue: BusinessReportSummary.empty,
    );
  }

  Future<List<TopCustomerEntry>> getTopCustomers(ReportDateRange range) async {
    final userId = _userId;
    if (userId == null) return const [];
    return _withFallback(
      local: () => _localTopCustomers(userId, range),
      remote: () => _remoteTopCustomers(userId, range),
      isEmpty: (list) => list.isEmpty,
      emptyValue: const <TopCustomerEntry>[],
    );
  }

  Future<ProfitLossReport> getProfitLoss(ReportDateRange range) async {
    final userId = _userId;
    if (userId == null) return ProfitLossReport.empty;
    return _withFallback(
      local: () => _localProfitLoss(userId, range),
      remote: () => _remoteProfitLoss(userId, range),
      isEmpty: (r) =>
          r.salesRevenue == 0 && r.otherIncome == 0 && r.expenses == 0,
      emptyValue: ProfitLossReport.empty,
    );
  }

  Future<List<SupplierReportEntry>> getSupplierReport(
    ReportDateRange range,
  ) async {
    final userId = _userId;
    if (userId == null) return const [];
    return _withFallback(
      local: () => _localSupplierReport(userId, range),
      remote: () => _remoteSupplierReport(userId, range),
      isEmpty: (list) => list.isEmpty,
      emptyValue: const <SupplierReportEntry>[],
    );
  }

  Future<List<SaleReturnEntry>> getSaleReturns(ReportDateRange range) async {
    final userId = _userId;
    if (userId == null) return const [];
    return _withFallback(
      local: () => _localSaleReturns(userId, range),
      remote: () => _remoteSaleReturns(userId, range),
      isEmpty: (list) => list.isEmpty,
      emptyValue: const <SaleReturnEntry>[],
    );
  }

  Future<T> _withFallback<T>({
    required Future<T> Function() local,
    required Future<T> Function() remote,
    required bool Function(T value) isEmpty,
    required T emptyValue,
  }) async {
    var result = emptyValue;
    var localFailed = false;
    try {
      result = await local();
      if (!isEmpty(result)) return result;
    } catch (e) {
      localFailed = true;
      print('⚠️ [ReportsService] Local report query failed: $e');
    }

    if (_connectivity.isOnline) {
      try {
        final remoteValue = await remote();
        if (!isEmpty(remoteValue) || localFailed) return remoteValue;
      } catch (e) {
        print('⚠️ [ReportsService] Supabase report fallback failed: $e');
      }
    }
    return result;
  }

  // ---------------------------------------------------------------------------
  // SQLite
  // ---------------------------------------------------------------------------

  Database get _db => DatabaseConfig.database;

  Future<BusinessReportSummary> _localBusinessSummary(
    String userId,
    ReportDateRange range,
  ) async {
    final db = _db;
    final sales = await _localSalesTotals(db, userId, range);
    final purchases = await _localPurchaseTotals(db, userId, range);
    final returns = await _localReturnTotals(db, userId, range);

    final dueReceived = await _localPartyTransactionSum(
      db,
      userId,
      range,
      transactionType: 'RECEIVED',
      customerType: 'customer',
    );
    final supplierPaid = await _localPartyTransactionSum(
      db,
      userId,
      range,
      transactionType: 'GIVEN',
      customerType: 'supplier',
    );
    final otherIncome = await _localCashboxSum(db, userId, range, 'cash_in');
    final cashOut = await _localCashboxSum(db, userId, range, 'cash_out');
    final expenses = await _localExpenseSum(db, userId, range);

    return BusinessReportSummary(
      cashSales: sales.cash - returns.amount,
      dueSales: sales.due,
      customerDueReceived: dueReceived,
      otherIncome: otherIncome,
      cashPurchases: purchases.cash,
      duePurchases: purchases.due,
      supplierDuePaid: supplierPaid,
      otherExpense: expenses + cashOut,
      productProfit: sales.revenue - sales.cost - returns.profit,
      productDueProfit: sales.dueProfit,
    );
  }

  /// Cash/due split of sales plus item-level revenue and cost.
  Future<_SalesTotals> _localSalesTotals(
    Database db,
    String userId,
    ReportDateRange range,
  ) async {
    final filter = _DateFilter(
      dateExpression: 'COALESCE(sale_date, created_at)',
      range: range,
    );
    final splitRows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(
          CASE
            WHEN LOWER(COALESCE(payment_status, 'paid')) = 'paid'
              THEN COALESCE(total_amount, cash_received, 0)
            ELSE MIN(COALESCE(cash_received, 0), COALESCE(total_amount, 0))
          END
        ), 0) AS cash_part,
        COALESCE(SUM(
          CASE
            WHEN LOWER(COALESCE(payment_status, 'paid')) = 'paid' THEN 0
            ELSE MAX(COALESCE(total_amount, 0) - COALESCE(cash_received, 0), 0)
          END
        ), 0) AS due_part
      FROM sales
      WHERE user_id = ? AND deleted_at IS NULL ${filter.sql}
    ''', [userId, ...filter.args]);

    final itemFilter = _DateFilter(
      dateExpression: 'COALESCE(s.sale_date, s.created_at)',
      range: range,
    );
    // Revenue/cost from items. Local sale_items may lack product_id, so the
    // product is matched by id first and by name second. Sales without any
    // item rows (quick sales) contribute their stored profit_margin.
    final profitRows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(COALESCE(si.subtotal, si.quantity * si.unit_price, 0)), 0)
          AS revenue,
        COALESCE(SUM(
          COALESCE(si.quantity, 0) * COALESCE(
            (SELECT p.cost FROM products p WHERE p.id = si.product_id),
            (SELECT p.cost FROM products p
              WHERE p.user_id = s.user_id AND p.name = si.product_name
              LIMIT 1),
            0
          )
        ), 0) AS cost
      FROM sale_items si
      INNER JOIN sales s ON s.id = si.sale_id
      WHERE s.user_id = ? AND s.deleted_at IS NULL ${itemFilter.sql}
    ''', [userId, ...itemFilter.args]);

    final quickFilter = _DateFilter(
      dateExpression: 'COALESCE(sale_date, created_at)',
      range: range,
    );
    final quickRows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(COALESCE(total_amount, 0)), 0) AS revenue,
        COALESCE(SUM(COALESCE(profit_margin, 0)), 0) AS profit
      FROM sales
      WHERE user_id = ? AND deleted_at IS NULL ${quickFilter.sql}
        AND NOT EXISTS (SELECT 1 FROM sale_items si WHERE si.sale_id = sales.id)
    ''', [userId, ...quickFilter.args]);

    // Profit of each sale (items, or stored profit_margin for quick sales)
    // with the share still owed; Σ profit × share is the due part of profit.
    final dueFilter = _DateFilter(
      dateExpression: 'COALESCE(s.sale_date, s.created_at)',
      range: range,
    );
    final dueProfitRows = await db.rawQuery('''
      SELECT s.payment_status AS status,
        COALESCE(s.total_amount, 0) AS total,
        COALESCE(s.cash_received, 0) AS received,
        CASE
          WHEN EXISTS (SELECT 1 FROM sale_items si WHERE si.sale_id = s.id)
          THEN (
            SELECT COALESCE(SUM(
              COALESCE(si.subtotal, si.quantity * si.unit_price, 0)
              - COALESCE(si.quantity, 0) * COALESCE(
                (SELECT p.cost FROM products p WHERE p.id = si.product_id),
                (SELECT p.cost FROM products p
                  WHERE p.user_id = s.user_id AND p.name = si.product_name
                  LIMIT 1),
                0
              )
            ), 0)
            FROM sale_items si WHERE si.sale_id = s.id
          )
          ELSE COALESCE(s.profit_margin, 0)
        END AS profit
      FROM sales s
      WHERE s.user_id = ? AND s.deleted_at IS NULL ${dueFilter.sql}
        AND LOWER(COALESCE(s.payment_status, 'paid')) <> 'paid'
    ''', [userId, ...dueFilter.args]);
    var dueProfit = 0.0;
    for (final row in dueProfitRows) {
      dueProfit += _asDouble(row['profit']) *
          saleDueShare(
            row['status'] as String?,
            _asDouble(row['total']),
            _asDouble(row['received']),
          );
    }

    final split = splitRows.first;
    final profit = profitRows.first;
    // Quick sales have no items: their cost is total minus stored profit.
    final quickRevenue = _asDouble(quickRows.first['revenue']);
    final quickProfit = _asDouble(quickRows.first['profit']);
    return _SalesTotals(
      cash: _asDouble(split['cash_part']),
      due: _asDouble(split['due_part']),
      revenue: _asDouble(profit['revenue']) + quickRevenue,
      cost: _asDouble(profit['cost']) + (quickRevenue - quickProfit),
      dueProfit: dueProfit,
    );
  }

  Future<_CashDue> _localPurchaseTotals(
    Database db,
    String userId,
    ReportDateRange range,
  ) async {
    final filter = _DateFilter(
      dateExpression: 'COALESCE(purchase_date, created_at)',
      range: range,
    );
    final rows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(
          CASE
            WHEN paid_amount IS NOT NULL AND paid_amount > 0 THEN paid_amount
            WHEN LOWER(COALESCE(payment_status, 'paid')) = 'paid'
              THEN COALESCE(total_amount, 0)
            ELSE 0
          END
        ), 0) AS cash_part,
        COALESCE(SUM(COALESCE(due_amount, 0)), 0) AS due_part
      FROM purchases
      WHERE user_id = ? AND deleted_at IS NULL ${filter.sql}
    ''', [userId, ...filter.args]);
    return _CashDue(
      cash: _asDouble(rows.first['cash_part']),
      due: _asDouble(rows.first['due_part']),
    );
  }

  Future<_ReturnTotals> _localReturnTotals(
    Database db,
    String userId,
    ReportDateRange range,
  ) async {
    final filter = _DateFilter(dateExpression: 'return_date', range: range);
    try {
      final rows = await db.rawQuery('''
        SELECT
          COALESCE(SUM(amount), 0) AS amount,
          COALESCE(SUM(profit_reversed), 0) AS profit
        FROM sale_returns
        WHERE user_id = ? ${filter.sql}
      ''', [userId, ...filter.args]);
      return _ReturnTotals(
        amount: _asDouble(rows.first['amount']),
        profit: _asDouble(rows.first['profit']),
      );
    } on DatabaseException {
      // Table missing on a database that has not migrated yet.
      return const _ReturnTotals(amount: 0, profit: 0);
    }
  }

  Future<double> _localPartyTransactionSum(
    Database db,
    String userId,
    ReportDateRange range, {
    required String transactionType,
    required String customerType,
  }) async {
    final filter = _DateFilter(
      dateExpression: 'COALESCE(ct.transaction_date, ct.created_at)',
      range: range,
    );
    final rows = await db.rawQuery('''
      SELECT COALESCE(SUM(ct.amount), 0) AS total
      FROM customer_transactions ct
      INNER JOIN customers c ON c.id = ct.customer_id
      WHERE ct.user_id = ?
        AND ct.deleted_at IS NULL
        AND c.deleted_at IS NULL
        AND UPPER(COALESCE(ct.transaction_type, '')) = ?
        AND LOWER(COALESCE(c.customer_type, 'customer')) = ?
        ${filter.sql}
    ''', [userId, transactionType, customerType, ...filter.args]);
    return _asDouble(rows.first['total']);
  }

  Future<double> _localCashboxSum(
    Database db,
    String userId,
    ReportDateRange range,
    String type,
  ) async {
    final filter = _DateFilter(
      dateExpression: 'COALESCE(transaction_date, created_at)',
      range: range,
    );
    final rows = await db.rawQuery('''
      SELECT COALESCE(SUM(amount), 0) AS total
      FROM cashbox_transactions
      WHERE user_id = ? AND transaction_type = ? ${filter.sql}
    ''', [userId, type, ...filter.args]);
    return _asDouble(rows.first['total']);
  }

  Future<double> _localExpenseSum(
    Database db,
    String userId,
    ReportDateRange range,
  ) async {
    final filter = _DateFilter(
      dateExpression: 'COALESCE(expense_date, created_at)',
      range: range,
    );
    final rows = await db.rawQuery('''
      SELECT COALESCE(SUM(amount), 0) AS total
      FROM expenses
      WHERE user_id = ? ${filter.sql}
    ''', [userId, ...filter.args]);
    return _asDouble(rows.first['total']);
  }

  Future<List<TopCustomerEntry>> _localTopCustomers(
    String userId,
    ReportDateRange range,
  ) async {
    final filter = _DateFilter(
      dateExpression: 'COALESCE(s.sale_date, s.created_at)',
      range: range,
    );
    final rows = await _db.rawQuery('''
      SELECT
        COALESCE(c.name, NULLIF(TRIM(s.customer_name), '')) AS name,
        COALESCE(c.phone, s.customer_phone) AS phone,
        COUNT(*) AS sale_count,
        COALESCE(SUM(COALESCE(s.total_amount, 0)), 0) AS total
      FROM sales s
      LEFT JOIN customers c ON c.id = s.customer_id
      WHERE s.user_id = ? AND s.deleted_at IS NULL ${filter.sql}
        AND (s.customer_id IS NOT NULL OR NULLIF(TRIM(s.customer_name), '') IS NOT NULL)
      GROUP BY COALESCE(s.customer_id, LOWER(TRIM(s.customer_name)))
      ORDER BY total DESC
      LIMIT 50
    ''', [userId, ...filter.args]);
    return rows
        .map(
          (row) => TopCustomerEntry(
            name: (row['name'] as String?) ?? 'অজানা কাস্টমার',
            phone: row['phone'] as String?,
            saleCount: (row['sale_count'] as num?)?.toInt() ?? 0,
            totalAmount: _asDouble(row['total']),
          ),
        )
        .toList();
  }

  Future<ProfitLossReport> _localProfitLoss(
    String userId,
    ReportDateRange range,
  ) async {
    final db = _db;
    final sales = await _localSalesTotals(db, userId, range);
    final returns = await _localReturnTotals(db, userId, range);
    final otherIncome = await _localCashboxSum(db, userId, range, 'cash_in');
    final cashOut = await _localCashboxSum(db, userId, range, 'cash_out');
    final expenses = await _localExpenseSum(db, userId, range);
    return ProfitLossReport(
      salesRevenue: sales.revenue,
      costOfGoods: sales.cost,
      returnedProfit: returns.profit,
      otherIncome: otherIncome,
      expenses: expenses + cashOut,
    );
  }

  Future<List<SupplierReportEntry>> _localSupplierReport(
    String userId,
    ReportDateRange range,
  ) async {
    final purchaseFilter = _DateFilter(
      dateExpression: 'COALESCE(p.purchase_date, p.created_at)',
      range: range,
    );
    final paymentFilter = _DateFilter(
      dateExpression: 'COALESCE(ct.transaction_date, ct.created_at)',
      range: range,
    );
    final rows = await _db.rawQuery('''
      SELECT
        c.name AS name,
        c.phone AS phone,
        COALESCE(c.total_due, 0) AS current_due,
        (SELECT COALESCE(SUM(COALESCE(p.total_amount, 0)), 0)
           FROM purchases p
          WHERE p.user_id = c.user_id AND p.supplier_id = c.id
            AND p.deleted_at IS NULL
            ${purchaseFilter.sql}) AS purchase_total,
        (SELECT COALESCE(SUM(COALESCE(p.paid_amount, 0)), 0)
           FROM purchases p
          WHERE p.user_id = c.user_id AND p.supplier_id = c.id
            AND p.deleted_at IS NULL
            ${purchaseFilter.sql}) AS paid_at_purchase,
        (SELECT COALESCE(SUM(ct.amount), 0)
           FROM customer_transactions ct
          WHERE ct.customer_id = c.id
            AND ct.deleted_at IS NULL
            AND UPPER(COALESCE(ct.transaction_type, '')) = 'GIVEN'
            ${paymentFilter.sql}) AS due_paid
      FROM customers c
      WHERE c.user_id = ? AND c.deleted_at IS NULL
        AND LOWER(COALESCE(c.customer_type, '')) = 'supplier'
      ORDER BY purchase_total DESC, c.name COLLATE NOCASE
    ''', [
      ...purchaseFilter.args,
      ...purchaseFilter.args,
      ...paymentFilter.args,
      userId,
    ]);
    return rows
        .map(
          (row) => SupplierReportEntry(
            name: (row['name'] as String?) ?? 'সাপ্লায়ার',
            phone: row['phone'] as String?,
            purchaseTotal: _asDouble(row['purchase_total']),
            paidAtPurchase: _asDouble(row['paid_at_purchase']),
            duePaid: _asDouble(row['due_paid']),
            currentDue: _asDouble(row['current_due']),
          ),
        )
        .toList();
  }

  Future<List<SaleReturnEntry>> _localSaleReturns(
    String userId,
    ReportDateRange range,
  ) async {
    final filter = _DateFilter(dateExpression: 'return_date', range: range);
    final rows = await _db.rawQuery('''
      SELECT * FROM sale_returns
      WHERE user_id = ? ${filter.sql}
      ORDER BY return_date DESC
    ''', [userId, ...filter.args]);
    return rows.map(_saleReturnFromRow).toList();
  }

  // ---------------------------------------------------------------------------
  // Supabase fallback (aggregated in Dart)
  // ---------------------------------------------------------------------------

  static const Set<String> _softDeleteTables = {
    'customers',
    'customer_transactions',
    'sales',
    'purchases',
    'products',
  };

  Future<List<Map<String, dynamic>>> _remoteRows(
    String table,
    String columns,
    String userId,
    ReportDateRange range, {
    String? dateColumn,
  }) async {
    var query =
        SupabaseConfig.client.from(table).select(columns).eq('user_id', userId);
    if (_softDeleteTables.contains(table)) {
      // Rows in the recycle bin never count in reports.
      query = query.isFilter('deleted_at', null);
    }
    if (dateColumn != null && range.start != null) {
      query = query.gte(dateColumn, range.start!.toIso8601String());
    }
    if (dateColumn != null && range.endExclusive != null) {
      query = query.lt(dateColumn, range.endExclusive!.toIso8601String());
    }
    final result = await query;
    return List<Map<String, dynamic>>.from(result as List);
  }

  Future<BusinessReportSummary> _remoteBusinessSummary(
    String userId,
    ReportDateRange range,
  ) async {
    final sales = await _remoteSales(userId, range);
    final salesTotals = await _remoteSalesTotals(userId, range, sales);

    final purchases = await _remoteRows(
      'purchases',
      'paid_amount, due_amount, total_amount, payment_status, purchase_date',
      userId,
      range,
      dateColumn: 'purchase_date',
    );
    var purchaseCash = 0.0;
    var purchaseDue = 0.0;
    for (final p in purchases) {
      final paid = _asDouble(p['paid_amount']);
      final status = (p['payment_status'] as String? ?? 'paid').toLowerCase();
      purchaseCash += paid > 0
          ? paid
          : (status == 'paid' ? _asDouble(p['total_amount']) : 0);
      purchaseDue += _asDouble(p['due_amount']);
    }

    final party = await _remotePartyTotals(userId, range);
    final cashbox = await _remoteCashboxTotals(userId, range);
    final expenses = await _remoteExpenseTotal(userId, range);
    final returns = await _remoteSaleReturns(userId, range);
    final returnAmount = returns.fold<double>(0, (sum, r) => sum + r.amount);

    return BusinessReportSummary(
      cashSales: salesTotals.cash - returnAmount,
      dueSales: salesTotals.due,
      customerDueReceived: party.customerReceived,
      otherIncome: cashbox.cashIn,
      cashPurchases: purchaseCash,
      duePurchases: purchaseDue,
      supplierDuePaid: party.supplierPaid,
      otherExpense: expenses + cashbox.cashOut,
      productProfit: salesTotals.revenue - salesTotals.cost,
      productDueProfit: salesTotals.dueProfit,
    );
  }

  Future<List<Map<String, dynamic>>> _remoteSales(
    String userId,
    ReportDateRange range,
  ) async {
    final rows = await _remoteRows(
      'sales',
      'id, total_amount, cash_received, payment_status, profit_margin, '
          'customer_id, customer_name, customer_phone, sale_date, created_at',
      userId,
      const ReportDateRange(),
    );
    return rows
        .where(
          (row) => range.contains(
            _parseDate(row['sale_date']) ?? _parseDate(row['created_at']),
          ),
        )
        .toList();
  }

  Future<_SalesTotals> _remoteSalesTotals(
    String userId,
    ReportDateRange range,
    List<Map<String, dynamic>> sales,
  ) async {
    var cash = 0.0;
    var due = 0.0;
    for (final sale in sales) {
      final total = _asDouble(sale['total_amount']);
      final received = _asDouble(sale['cash_received']);
      final status =
          (sale['payment_status'] as String? ?? 'paid').toLowerCase();
      if (status == 'paid') {
        cash += total;
      } else {
        cash += received < total ? received : total;
        due += total - received > 0 ? total - received : 0;
      }
    }

    var revenue = 0.0;
    var cost = 0.0;
    final saleIds = sales.map((s) => s['id']).whereType<String>().toList();
    final withItems = <String>{};
    final profitBySale = <String, double>{};
    if (saleIds.isNotEmpty) {
      final items = await SupabaseConfig.client
          .from('sale_items')
          .select('sale_id, product_id, quantity, unit_price, subtotal')
          .inFilter('sale_id', saleIds);
      final products = await _remoteRows(
        'products',
        'id, cost',
        userId,
        const ReportDateRange(),
      );
      final costById = {
        for (final p in products) p['id'] as String: _asDouble(p['cost']),
      };
      for (final item in List<Map<String, dynamic>>.from(items as List)) {
        withItems.add(item['sale_id'] as String);
        final qty = _asDouble(item['quantity']);
        final subtotal = item['subtotal'] != null
            ? _asDouble(item['subtotal'])
            : qty * _asDouble(item['unit_price']);
        final itemCost = qty * (costById[item['product_id']] ?? 0);
        revenue += subtotal;
        cost += itemCost;
        final saleId = item['sale_id'] as String;
        profitBySale[saleId] = (profitBySale[saleId] ?? 0) + subtotal - itemCost;
      }
    }
    for (final sale in sales) {
      if (!withItems.contains(sale['id'])) {
        // Quick sale: cost is total minus stored profit.
        final total = _asDouble(sale['total_amount']);
        revenue += total;
        cost += total - _asDouble(sale['profit_margin']);
      }
    }
    var dueProfit = 0.0;
    for (final sale in sales) {
      final id = sale['id'] as String?;
      final saleProfit = id != null && withItems.contains(id)
          ? (profitBySale[id] ?? 0)
          : _asDouble(sale['profit_margin']);
      dueProfit += saleProfit *
          saleDueShare(
            sale['payment_status'] as String?,
            _asDouble(sale['total_amount']),
            _asDouble(sale['cash_received']),
          );
    }
    return _SalesTotals(
      cash: cash,
      due: due,
      revenue: revenue,
      cost: cost,
      dueProfit: dueProfit,
    );
  }

  Future<({double customerReceived, double supplierPaid})> _remotePartyTotals(
    String userId,
    ReportDateRange range,
  ) async {
    final customers = await _remoteRows(
      'customers',
      'id, customer_type',
      userId,
      const ReportDateRange(),
    );
    final typeById = {
      for (final c in customers)
        c['id'] as String:
            (c['customer_type'] as String? ?? 'customer').toLowerCase(),
    };
    final txns = await _remoteRows(
      'customer_transactions',
      'customer_id, transaction_type, amount, transaction_date, created_at',
      userId,
      const ReportDateRange(),
    );
    var received = 0.0;
    var paid = 0.0;
    for (final t in txns) {
      final date =
          _parseDate(t['transaction_date']) ?? _parseDate(t['created_at']);
      if (!range.contains(date)) continue;
      final type = (t['transaction_type'] as String? ?? '').toUpperCase();
      final partyType = typeById[t['customer_id']] ?? 'customer';
      if (type == 'RECEIVED' && partyType == 'customer') {
        received += _asDouble(t['amount']);
      } else if (type == 'GIVEN' && partyType == 'supplier') {
        paid += _asDouble(t['amount']);
      }
    }
    return (customerReceived: received, supplierPaid: paid);
  }

  Future<({double cashIn, double cashOut})> _remoteCashboxTotals(
    String userId,
    ReportDateRange range,
  ) async {
    final rows = await _remoteRows(
      'cashbox_transactions',
      'transaction_type, amount, transaction_date',
      userId,
      range,
      dateColumn: 'transaction_date',
    );
    var cashIn = 0.0;
    var cashOut = 0.0;
    for (final row in rows) {
      if (row['transaction_type'] == 'cash_in') {
        cashIn += _asDouble(row['amount']);
      } else if (row['transaction_type'] == 'cash_out') {
        cashOut += _asDouble(row['amount']);
      }
    }
    return (cashIn: cashIn, cashOut: cashOut);
  }

  Future<double> _remoteExpenseTotal(
    String userId,
    ReportDateRange range,
  ) async {
    final rows = await _remoteRows(
      'expenses',
      'amount, expense_date',
      userId,
      range,
      dateColumn: 'expense_date',
    );
    return rows.fold<double>(0, (sum, row) => sum + _asDouble(row['amount']));
  }

  Future<List<TopCustomerEntry>> _remoteTopCustomers(
    String userId,
    ReportDateRange range,
  ) async {
    final sales = await _remoteSales(userId, range);
    final grouped =
        <String, ({String name, String? phone, int count, double total})>{};
    for (final sale in sales) {
      final name = (sale['customer_name'] as String?)?.trim();
      final customerId = sale['customer_id'] as String?;
      if (customerId == null && (name == null || name.isEmpty)) continue;
      final key = customerId ?? name!.toLowerCase();
      final existing = grouped[key];
      grouped[key] = (
        name: existing?.name ??
            (name == null || name.isEmpty ? 'অজানা কাস্টমার' : name),
        phone: existing?.phone ?? sale['customer_phone'] as String?,
        count: (existing?.count ?? 0) + 1,
        total: (existing?.total ?? 0) + _asDouble(sale['total_amount']),
      );
    }
    final list = grouped.values
        .map(
          (g) => TopCustomerEntry(
            name: g.name,
            phone: g.phone,
            saleCount: g.count,
            totalAmount: g.total,
          ),
        )
        .toList()
      ..sort((a, b) => b.totalAmount.compareTo(a.totalAmount));
    return list.take(50).toList();
  }

  Future<ProfitLossReport> _remoteProfitLoss(
    String userId,
    ReportDateRange range,
  ) async {
    final sales = await _remoteSales(userId, range);
    final totals = await _remoteSalesTotals(userId, range, sales);
    final cashbox = await _remoteCashboxTotals(userId, range);
    final expenses = await _remoteExpenseTotal(userId, range);
    var returnedProfit = 0.0;
    try {
      final rows = await _remoteRows(
        'sale_returns',
        'profit_reversed, return_date',
        userId,
        range,
        dateColumn: 'return_date',
      );
      returnedProfit = rows.fold<double>(
        0,
        (sum, row) => sum + _asDouble(row['profit_reversed']),
      );
    } catch (_) {
      // sale_returns may not exist remotely yet.
    }
    return ProfitLossReport(
      salesRevenue: totals.revenue,
      costOfGoods: totals.cost,
      returnedProfit: returnedProfit,
      otherIncome: cashbox.cashIn,
      expenses: expenses + cashbox.cashOut,
    );
  }

  Future<List<SupplierReportEntry>> _remoteSupplierReport(
    String userId,
    ReportDateRange range,
  ) async {
    final suppliers = await SupabaseConfig.client
        .from('customers')
        .select('id, name, phone, total_due')
        .eq('user_id', userId)
        .eq('customer_type', 'supplier')
        .isFilter('deleted_at', null);
    final purchases = await _remoteRows(
      'purchases',
      'supplier_id, total_amount, paid_amount, purchase_date',
      userId,
      range,
      dateColumn: 'purchase_date',
    );
    final txns = await _remoteRows(
      'customer_transactions',
      'customer_id, transaction_type, amount, transaction_date, created_at',
      userId,
      const ReportDateRange(),
    );
    final entries = <SupplierReportEntry>[];
    for (final s in List<Map<String, dynamic>>.from(suppliers as List)) {
      final id = s['id'];
      final own = purchases.where((p) => p['supplier_id'] == id);
      final duePaid = txns
          .where(
            (t) =>
                t['customer_id'] == id &&
                (t['transaction_type'] as String? ?? '').toUpperCase() ==
                    'GIVEN' &&
                range.contains(
                  _parseDate(t['transaction_date']) ??
                      _parseDate(t['created_at']),
                ),
          )
          .fold<double>(0, (sum, t) => sum + _asDouble(t['amount']));
      entries.add(
        SupplierReportEntry(
          name: (s['name'] as String?) ?? 'সাপ্লায়ার',
          phone: s['phone'] as String?,
          purchaseTotal: own.fold<double>(
              0, (sum, p) => sum + _asDouble(p['total_amount'])),
          paidAtPurchase: own.fold<double>(
              0, (sum, p) => sum + _asDouble(p['paid_amount'])),
          duePaid: duePaid,
          currentDue: _asDouble(s['total_due']),
        ),
      );
    }
    entries.sort((a, b) => b.purchaseTotal.compareTo(a.purchaseTotal));
    return entries;
  }

  Future<List<SaleReturnEntry>> _remoteSaleReturns(
    String userId,
    ReportDateRange range,
  ) async {
    try {
      final rows = await _remoteRows(
        'sale_returns',
        '*',
        userId,
        range,
        dateColumn: 'return_date',
      );
      final list = rows.map(_saleReturnFromRow).toList()
        ..sort((a, b) => b.returnDate.compareTo(a.returnDate));
      return list;
    } catch (_) {
      // sale_returns may not exist remotely yet.
      return const [];
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  static SaleReturnEntry _saleReturnFromRow(Map<String, dynamic> row) {
    Object? items = row['items_json'];
    if (items is String && items.isNotEmpty) {
      try {
        items = jsonDecode(items);
      } catch (_) {
        items = null;
      }
    }
    final itemCount = items is List ? items.length : 0;
    return SaleReturnEntry(
      id: row['id'] as String,
      saleNumber: row['sale_number'] as String?,
      customerName: row['customer_name'] as String?,
      amount: _asDouble(row['amount']),
      returnDate: _parseDate(row['return_date']) ?? DateTime.now(),
      note: row['note'] as String?,
      itemCount: itemCount,
    );
  }

  static DateTime? _parseDate(Object? value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString())?.toLocal();
  }

  static double _asDouble(Object? value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}

class _SalesTotals {
  const _SalesTotals({
    required this.cash,
    required this.due,
    required this.revenue,
    required this.cost,
    this.dueProfit = 0,
  });

  final double cash;
  final double due;
  final double revenue;
  final double cost;

  /// Σ per-sale profit × due share (see [saleDueShare]).
  final double dueProfit;
}

class _CashDue {
  const _CashDue({required this.cash, required this.due});

  final double cash;
  final double due;
}

class _ReturnTotals {
  const _ReturnTotals({required this.amount, required this.profit});

  final double amount;
  final double profit;
}

class _DateFilter {
  _DateFilter({
    required this.dateExpression,
    required this.range,
  });

  final String dateExpression;
  final ReportDateRange range;

  String get sql {
    final clauses = <String>[];
    if (range.start != null) {
      clauses.add('date($dateExpression) >= date(?)');
    }
    if (range.endExclusive != null) {
      clauses.add('date($dateExpression) < date(?)');
    }
    if (clauses.isEmpty) return '';
    return 'AND ${clauses.join(' AND ')}';
  }

  List<String> get args {
    final values = <String>[];
    if (range.start != null) {
      values.add(range.start!.toIso8601String());
    }
    if (range.endExclusive != null) {
      values.add(range.endExclusive!.toIso8601String());
    }
    return values;
  }
}
