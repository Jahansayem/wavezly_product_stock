import 'package:flutter/material.dart';
import 'package:wavezly/screens/reports/report_common.dart';
import 'package:wavezly/services/reports_service.dart';

/// লাভ-ক্ষতি: income statement for the selected period.
class ProfitLossReportScreen extends StatelessWidget {
  ProfitLossReportScreen({super.key, ReportPeriodController? controller})
      : controller = controller ?? ReportPeriodController();

  final ReportPeriodController controller;

  @override
  Widget build(BuildContext context) {
    final service = ReportsService();
    return PeriodReportScaffold<ProfitLossReport>(
      title: 'লাভ-ক্ষতি',
      controller: controller,
      load: service.getProfitLoss,
      isEmpty: (r) =>
          r.salesRevenue == 0 && r.otherIncome == 0 && r.expenses == 0,
      emptyIcon: Icons.trending_up,
      emptyMessage: 'এই সময়ে কোনো বিক্রি বা খরচ নেই',
      builder: (context, r) {
        const divider = Divider(height: 1, color: ReportColors.border);
        final profitColor =
            r.netProfit < 0 ? ReportColors.red : ReportColors.green;
        return [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: ReportCard(
              child: Column(
                children: [
                  ReportValueLine(
                    label: 'মোট বিক্রি',
                    value: ReportFormat.currency(r.salesRevenue),
                    color: ReportColors.green,
                  ),
                  divider,
                  ReportValueLine(
                    label: 'বিক্রিত পণ্যের ক্রয় মূল্য',
                    value: '- ${ReportFormat.currency(r.costOfGoods)}',
                    color: ReportColors.red,
                  ),
                  if (r.returnedProfit != 0) ...[
                    divider,
                    ReportValueLine(
                      label: 'বিক্রি ফেরতের লাভ বাদ',
                      value: '- ${ReportFormat.currency(r.returnedProfit)}',
                      color: ReportColors.red,
                    ),
                  ],
                  divider,
                  ReportValueLine(
                    label: 'পণ্য বিক্রি থেকে লাভ',
                    caption: '(বিক্রয় - ক্রয় মূল্য)',
                    value: ReportFormat.currency(r.grossProfit),
                    color: r.grossProfit < 0
                        ? ReportColors.red
                        : ReportColors.green,
                    bold: true,
                  ),
                  divider,
                  ReportValueLine(
                    label: 'অন্যান্য আয়',
                    value: '+ ${ReportFormat.currency(r.otherIncome)}',
                    color: ReportColors.green,
                  ),
                  divider,
                  ReportValueLine(
                    label: 'অন্যান্য খরচ',
                    value: '- ${ReportFormat.currency(r.expenses)}',
                    color: ReportColors.red,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: ReportCard(
              color: ReportColors.highlight,
              child: ReportValueLine(
                label: r.netProfit < 0 ? 'নিট ক্ষতি' : 'নিট লাভ',
                caption: '(পণ্য বিক্রি থেকে লাভ + অন্যান্য আয় - অন্যান্য খরচ)',
                value: ReportFormat.currency(r.netProfit.abs()),
                color: profitColor,
                bold: true,
              ),
            ),
          ),
        ];
      },
    );
  }
}
