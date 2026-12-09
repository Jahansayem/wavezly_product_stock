import 'package:flutter/material.dart';
import 'package:wavezly/screens/reports/report_common.dart';
import 'package:wavezly/services/reports_service.dart';

/// বিক্রি ফেরত: sales returns recorded in the selected period.
class SaleReturnsReportScreen extends StatelessWidget {
  SaleReturnsReportScreen({super.key, ReportPeriodController? controller})
      : controller = controller ?? ReportPeriodController();

  final ReportPeriodController controller;

  @override
  Widget build(BuildContext context) {
    final service = ReportsService();
    return PeriodReportScaffold<List<SaleReturnEntry>>(
      title: 'বিক্রি ফেরত',
      controller: controller,
      load: service.getSaleReturns,
      isEmpty: (list) => list.isEmpty,
      emptyIcon: Icons.assignment_return_outlined,
      emptyMessage:
          'এই সময়ে কোনো বিক্রি ফেরত নেই\nবিক্রির খাতায় বিক্রিতে ট্যাপ করে ফেরত নিন',
      builder: (context, list) {
        final total = list.fold<double>(0, (sum, e) => sum + e.amount);
        return [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: ReportCard(
              child: ReportValueLine(
                label:
                    'মোট ${ReportFormat.digits(list.length.toString())} টি ফেরত',
                value: ReportFormat.currency(total),
                color: ReportColors.red,
                bold: true,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: ReportCard(
              child: Column(
                children: [
                  for (var i = 0; i < list.length; i++) ...[
                    if (i > 0)
                      const Divider(height: 1, color: ReportColors.border),
                    _ReturnTile(entry: list[i]),
                  ],
                ],
              ),
            ),
          ),
        ];
      },
    );
  }
}

class _ReturnTile extends StatelessWidget {
  const _ReturnTile({required this.entry});

  final SaleReturnEntry entry;

  @override
  Widget build(BuildContext context) {
    final details = [
      ReportFormat.shortDate(entry.returnDate),
      if (entry.customerName != null && entry.customerName!.trim().isNotEmpty)
        entry.customerName!.trim(),
      '${ReportFormat.digits(entry.itemCount.toString())} টি পণ্য',
    ].join(' • ');
    return ListTile(
      leading: const CircleAvatar(
        backgroundColor: Color(0xFFFDECEC),
        foregroundColor: ReportColors.red,
        child: Icon(Icons.assignment_return_outlined),
      ),
      title: Text(
        entry.saleNumber ?? 'বিক্রি',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        [
          details,
          if (entry.note != null && entry.note!.isNotEmpty) entry.note!,
        ].join('\n'),
        style: const TextStyle(fontSize: 12, color: ReportColors.muted),
      ),
      isThreeLine: entry.note != null && entry.note!.isNotEmpty,
      trailing: Text(
        ReportFormat.currency(entry.amount),
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          color: ReportColors.red,
          fontSize: 15,
        ),
      ),
    );
  }
}
