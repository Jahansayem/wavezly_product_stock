import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/screens/reports/report_common.dart';
import 'package:wavezly/services/reports_service.dart';

void main() {
  group('ReportPeriodController', () {
    test('month range covers the whole month and shifts', () {
      final c = ReportPeriodController(anchorDate: DateTime(2026, 12, 9));
      expect(c.range.start, DateTime(2026, 12));
      expect(c.range.endExclusive, DateTime(2027));
      expect(c.rangeLabel, '০১ ডিসেম্বর, ২৬ - ৩১ ডিসেম্বর, ২৬');
      expect(c.badgeLabel, 'ডিসেম্বর ২০২৬');

      c.shift(1);
      expect(c.range.start, DateTime(2027));
      expect(c.range.endExclusive, DateTime(2027, 2));
      c.shift(-2);
      expect(c.range.start, DateTime(2026, 11));
    });

    test('day and year ranges', () {
      final day = ReportPeriodController(
        period: ReportPeriod.day,
        anchorDate: DateTime(2026, 3, 31, 18),
      );
      expect(day.range.start, DateTime(2026, 3, 31));
      expect(day.range.endExclusive, DateTime(2026, 4));
      day.shift(1);
      expect(day.range.start, DateTime(2026, 4));

      final year = ReportPeriodController(
        period: ReportPeriod.year,
        anchorDate: DateTime(2026, 6, 1),
      );
      expect(year.range.start, DateTime(2026));
      expect(year.range.endExclusive, DateTime(2027));
    });

    test('all time is unbounded and cannot shift', () {
      final c = ReportPeriodController(period: ReportPeriod.allTime);
      expect(c.range.start, isNull);
      expect(c.range.endExclusive, isNull);
      expect(c.canShift, isFalse);
      expect(c.rangeLabel, 'সব সময়');
    });

    test('custom range is inclusive of its end day and shifts by length', () {
      final c = ReportPeriodController(
        period: ReportPeriod.custom,
        customRange: DateTimeRange(
          start: DateTime(2026, 1, 10),
          end: DateTime(2026, 1, 16),
        ),
      );
      expect(c.range.start, DateTime(2026, 1, 10));
      expect(c.range.endExclusive, DateTime(2026, 1, 17));
      c.shift(1);
      expect(c.range.start, DateTime(2026, 1, 17));
      expect(c.range.endExclusive, DateTime(2026, 1, 24));
    });

    test('copy keeps the selection independent', () {
      final c = ReportPeriodController(anchorDate: DateTime(2026, 5, 2));
      final copy = c.copy();
      copy.shift(1);
      expect(c.range.start, DateTime(2026, 5));
      expect(copy.range.start, DateTime(2026, 6));
    });
  });

  group('ReportDateRange.contains', () {
    final range = ReportDateRange(
      start: DateTime(2026, 12),
      endExclusive: DateTime(2027),
    );
    test('includes the last day and excludes the next', () {
      expect(range.contains(DateTime(2026, 12, 31, 23, 59)), isTrue);
      expect(range.contains(DateTime(2027, 1, 1)), isFalse);
      expect(range.contains(DateTime(2026, 11, 30)), isFalse);
      expect(const ReportDateRange().contains(null), isTrue);
    });
  });

  group('ReportFormat', () {
    test('currency uses Bangla digits and separators', () {
      expect(ReportFormat.currency(24300), '২৪,৩০০ ৳');
      expect(ReportFormat.currency(-1500.4), '-১,৫০০.৪০ ৳');
      expect(ReportFormat.currency(0), '০ ৳');
    });
  });

  group('BusinessReportSummary', () {
    const summary = BusinessReportSummary(
      cashSales: 45000,
      dueSales: 8500,
      customerDueReceived: 12000,
      otherIncome: 2500,
      cashPurchases: 28000,
      duePurchases: 5000,
      supplierDuePaid: 7500,
      otherExpense: 3200,
      productProfit: 12500,
    );

    test('grand balance follows the formula on cash figures', () {
      // (45000 + 12000 + 2500) - (28000 + 7500 + 3200)
      expect(summary.grandBalance, 20800);
    });

    test('rows carry cash, due and total in design order', () {
      final rows = summary.rows;
      expect(rows, hasLength(6));
      expect(rows.first.total, 53500);
      expect(rows[3].total, 33000);
      expect(rows.where((r) => r.isIncome), hasLength(3));
      expect(rows.last.due, 0);
    });

    test('profit splits into cash and due parts that add up', () {
      const split = BusinessReportSummary(
        cashSales: 0,
        dueSales: 0,
        customerDueReceived: 0,
        otherIncome: 0,
        cashPurchases: 0,
        duePurchases: 0,
        supplierDuePaid: 0,
        otherExpense: 0,
        productProfit: 900,
        productDueProfit: 250,
      );
      expect(split.productCashProfit, 650);
      expect(split.productCashProfit + split.productDueProfit, 900);
      expect(summary.productDueProfit, 0);
      expect(summary.productCashProfit, 12500);
    });

    test('row labels split into title and caption', () {
      final rows = summary.rows;
      expect(rows[0].labelParts.title, 'নগদ বেচা');
      expect(rows[0].labelParts.caption, '(কাস্টমার বাকি বাদে)');
      expect(rows[1].labelParts.caption, isNull);
      expect(rows[3].labelParts.title, 'নগদ কেনা');
    });

    test('empty summary reports empty', () {
      expect(BusinessReportSummary.empty.isEmpty, isTrue);
      expect(summary.isEmpty, isFalse);
    });
  });

  group('saleDueShare', () {
    test('paid sales owe nothing', () {
      expect(saleDueShare('paid', 1000, 0), 0);
      expect(saleDueShare(null, 1000, 0), 0);
      expect(saleDueShare('PAID', 1000, 0), 0);
    });
    test('partial and unpaid sales owe the unpaid part', () {
      expect(saleDueShare('partial', 1000, 250), 0.75);
      expect(saleDueShare('due', 1000, 0), 1);
      expect(saleDueShare('due', 1000, 1200), 0);
      expect(saleDueShare('due', 0, 0), 0);
      expect(saleDueShare('due', 1000, -50), 1);
    });
  });

  group('ProfitLossReport', () {
    test('net profit subtracts cost, returns and expenses', () {
      const r = ProfitLossReport(
        salesRevenue: 100000,
        costOfGoods: 70000,
        returnedProfit: 1000,
        otherIncome: 2000,
        expenses: 5000,
      );
      expect(r.grossProfit, 29000);
      expect(r.netProfit, 26000);
    });
  });
}
