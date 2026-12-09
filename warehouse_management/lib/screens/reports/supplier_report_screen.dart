import 'package:flutter/material.dart';
import 'package:wavezly/screens/reports/report_common.dart';
import 'package:wavezly/services/reports_service.dart';

/// সাপ্লায়ার রিপোর্ট: purchases and payments per supplier.
class SupplierReportScreen extends StatelessWidget {
  SupplierReportScreen({super.key, ReportPeriodController? controller})
      : controller = controller ?? ReportPeriodController();

  final ReportPeriodController controller;

  @override
  Widget build(BuildContext context) {
    final service = ReportsService();
    return PeriodReportScaffold<List<SupplierReportEntry>>(
      title: 'সাপ্লায়ার রিপোর্ট',
      controller: controller,
      load: service.getSupplierReport,
      isEmpty: (list) => list.isEmpty,
      emptyIcon: Icons.local_shipping_outlined,
      emptyMessage: 'কোনো সাপ্লায়ার পাওয়া যায়নি',
      builder: (context, list) {
        double sum(double Function(SupplierReportEntry e) pick) =>
            list.fold<double>(0, (total, e) => total + pick(e));
        return [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                _TotalBox(
                  label: 'মোট কেনা',
                  value: sum((e) => e.purchaseTotal),
                  color: ReportColors.text,
                ),
                const SizedBox(width: 8),
                _TotalBox(
                  label: 'পরিশোধ',
                  value: sum((e) => e.paidAtPurchase + e.duePaid),
                  color: ReportColors.green,
                ),
                const SizedBox(width: 8),
                _TotalBox(
                  label: 'বর্তমান বাকি',
                  value: sum((e) => e.currentDue),
                  color: ReportColors.red,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          for (final entry in list)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: _SupplierCard(entry: entry),
            ),
        ];
      },
    );
  }
}

class _TotalBox extends StatelessWidget {
  const _TotalBox({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: ReportCard(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 12, color: ReportColors.muted),
            ),
            const SizedBox(height: 4),
            FittedBox(
              child: Text(
                ReportFormat.currency(value),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SupplierCard extends StatelessWidget {
  const _SupplierCard({required this.entry});

  final SupplierReportEntry entry;

  @override
  Widget build(BuildContext context) {
    Widget cell(String label, double value, Color color) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 11, color: ReportColors.muted),
              ),
              const SizedBox(height: 2),
              Text(
                ReportFormat.currency(value),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        );

    return ReportCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            entry.name,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: ReportColors.text,
            ),
          ),
          if (entry.phone != null && entry.phone!.isNotEmpty)
            Text(
              ReportFormat.digits(entry.phone!),
              style: const TextStyle(fontSize: 12, color: ReportColors.muted),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              cell('কেনা', entry.purchaseTotal, ReportColors.text),
              cell(
                'পরিশোধ',
                entry.paidAtPurchase + entry.duePaid,
                ReportColors.green,
              ),
              cell('বর্তমান বাকি', entry.currentDue, ReportColors.red),
            ],
          ),
        ],
      ),
    );
  }
}
