import 'package:flutter/material.dart';
import 'package:wavezly/screens/reports/report_common.dart';
import 'package:wavezly/services/reports_service.dart';

/// সেরা কাস্টমার: customers ranked by sales in the selected period.
class TopCustomersReportScreen extends StatelessWidget {
  TopCustomersReportScreen({super.key, ReportPeriodController? controller})
      : controller = controller ?? ReportPeriodController();

  final ReportPeriodController controller;

  @override
  Widget build(BuildContext context) {
    final service = ReportsService();
    return PeriodReportScaffold<List<TopCustomerEntry>>(
      title: 'সেরা কাস্টমার',
      controller: controller,
      load: service.getTopCustomers,
      isEmpty: (list) => list.isEmpty,
      emptyIcon: Icons.emoji_events_outlined,
      emptyMessage: 'এই সময়ে কাস্টমারের নামে কোনো বিক্রি নেই',
      builder: (context, list) {
        final total = list.fold<double>(0, (sum, e) => sum + e.totalAmount);
        return [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: ReportCard(
              child: ReportValueLine(
                label:
                    'মোট ${ReportFormat.digits(list.length.toString())} জন কাস্টমার',
                value: ReportFormat.currency(total),
                color: ReportColors.green,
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
                    _CustomerTile(rank: i + 1, entry: list[i]),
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

class _CustomerTile extends StatelessWidget {
  const _CustomerTile({required this.rank, required this.entry});

  final int rank;
  final TopCustomerEntry entry;

  @override
  Widget build(BuildContext context) {
    final medal = rank <= 3;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor:
            medal ? const Color(0xFFFFF4D6) : const Color(0xFFF3F4F6),
        foregroundColor: medal ? const Color(0xFF92400E) : ReportColors.muted,
        child: Text(
          ReportFormat.digits(rank.toString()),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      title: Text(
        entry.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        [
          if (entry.phone != null && entry.phone!.isNotEmpty)
            ReportFormat.digits(entry.phone!),
          '${ReportFormat.digits(entry.saleCount.toString())} টি বিক্রি',
        ].join(' • '),
        style: const TextStyle(fontSize: 12, color: ReportColors.muted),
      ),
      trailing: Text(
        ReportFormat.currency(entry.totalAmount),
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          color: ReportColors.green,
          fontSize: 15,
        ),
      ),
    );
  }
}
