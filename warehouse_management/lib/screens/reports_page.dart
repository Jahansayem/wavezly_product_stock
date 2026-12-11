import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/features/tour/tour_step.dart';
import 'package:wavezly/features/tour/tour_target.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/models/cashbox_transaction.dart';
import 'package:wavezly/repositories/cashbox_repository.dart';
import 'package:wavezly/screens/cashbox_entry_screen.dart';
import 'package:wavezly/screens/expense_list_screen.dart';
import 'package:wavezly/screens/purchase_book_screen.dart';
import 'package:wavezly/screens/reports/profit_loss_report_screen.dart';
import 'package:wavezly/screens/reports/report_common.dart';
import 'package:wavezly/screens/reports/sale_returns_report_screen.dart';
import 'package:wavezly/screens/reports/supplier_report_screen.dart';
import 'package:wavezly/screens/reports/top_customers_report_screen.dart';
import 'package:wavezly/screens/sales_book_screen.dart';
import 'package:wavezly/screens/stock_book_screen_v2.dart';
import 'package:wavezly/services/pdf_export_service.dart';
import 'package:wavezly/services/reports_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';

/// ব্যবসার রিপোর্ট: cash-flow report for a period, product profit, and
/// links to the other reports.
class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  final ReportsService _reportsService = ReportsService();
  final PdfExportService _pdfExportService = PdfExportService();
  final CashboxRepository _cashboxRepository = CashboxRepository();
  final ReportPeriodController _period = ReportPeriodController();

  BusinessReportSummary _summary = BusinessReportSummary.empty;
  bool _isLoading = true;
  bool _isExporting = false;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _loadReportData();
  }

  @override
  void dispose() {
    _period.dispose();
    super.dispose();
  }

  Future<void> _loadReportData() async {
    final requestId = ++_requestId;
    setState(() => _isLoading = true);
    try {
      final summary = await _reportsService.getBusinessSummary(_period.range);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _summary = summary;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _summary = BusinessReportSummary.empty;
        _isLoading = false;
      });
      _showSnack(AppStrings.of(context).reportLoadError);
    }
  }

  Future<void> _openCashboxEntry(TransactionType type) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CashboxEntryScreen(transactionType: type),
      ),
    );
    _cashboxRepository.triggerCashboxSyncIfNeeded();
    if (mounted) await _loadReportData();
  }

  Future<void> _openScreen(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) await _loadReportData();
  }

  Future<void> _downloadPdf() async {
    if (_isExporting || _isLoading) return;
    setState(() => _isExporting = true);
    try {
      await _pdfExportService.exportBusinessReport(
        summary: _summary,
        dateRangeLabel: _pdfRangeLabel(),
      );
    } catch (_) {
      _showSnack(AppStrings.of(context).reportPdfError);
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  /// PDF labels are English, so the period is written with Latin digits.
  String _pdfRangeLabel() {
    final range = _period.range;
    if (range.start == null) return 'All time';
    String fmt(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    final end = range.endExclusive!.subtract(const Duration(days: 1));
    if (end == range.start) return fmt(range.start!);
    return '${fmt(range.start!)} - ${fmt(end)}';
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      backgroundColor: ColorPalette.canvas,
      appBar: ReportHeader(
        title: strings.reportTitle,
        actions: [
          _isExporting
              ? const SizedBox(
                  width: HkSize.minTap,
                  height: HkSize.minTap,
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                )
              : HkIconButton(
                  icon: Icons.picture_as_pdf_outlined,
                  filled: true,
                  tooltip: strings.reportPdf,
                  onPressed: _downloadPdf,
                ),
          HkIconButton(
            icon: Icons.help_outline,
            filled: true,
            tooltip: strings.reportHelp,
            onPressed: () => _showSnack(strings.reportHelpText),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: ColorPalette.primary,
        onRefresh: _loadReportData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.only(
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            ReportPeriodBar(
              controller: _period,
              onChanged: _loadReportData,
            ),
            const SizedBox(height: HkSpace.gap),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 80),
                child: Center(
                  child: CircularProgressIndicator(color: ColorPalette.primary),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: HkSpace.screenMargin,
                ),
                child: Column(
                  children: [
                    TourTarget(
                      id: TourIds.reportSales,
                      child: _SalesReportSection(summary: _summary),
                    ),
                    const SizedBox(height: 16),
                    TourTarget(
                      id: TourIds.reportIncomeExpense,
                      child: _OtherIncomeExpense(
                        income: _summary.otherIncome,
                        expense: _summary.otherExpense,
                        onAddIncome: () =>
                            _openCashboxEntry(TransactionType.cashIn),
                        onAddExpense: () =>
                            _openCashboxEntry(TransactionType.cashOut),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            _buildReportsGrid(strings),
          ],
        ),
      ),
    );
  }

  Widget _buildReportsGrid(AppStrings strings) {
    final items = [
      _ReportTileData(
        icon: Icons.point_of_sale,
        label: strings.reportSales,
        color: ColorPalette.primary,
        onTap: () => _openScreen(const SalesBookScreen()),
      ),
      _ReportTileData(
        icon: Icons.shopping_cart_outlined,
        label: strings.reportPurchases,
        color: ColorPalette.orange600,
        onTap: () => _openScreen(const PurchaseBookScreen()),
      ),
      _ReportTileData(
        icon: Icons.inventory_2_outlined,
        label: strings.reportStock,
        color: ColorPalette.primary,
        onTap: () => _openScreen(const StockBookScreenV2()),
      ),
      _ReportTileData(
        icon: Icons.receipt_long_outlined,
        label: strings.reportExpenses,
        color: ColorPalette.danger,
        onTap: () => _openScreen(const ExpenseListScreen()),
      ),
      _ReportTileData(
        icon: Icons.workspace_premium_outlined,
        label: strings.reportTopCustomers,
        color: ColorPalette.orange600,
        onTap: () => _openScreen(
          TopCustomersReportScreen(controller: _period.copy()),
        ),
      ),
      _ReportTileData(
        icon: Icons.trending_up,
        label: strings.reportProfitLoss,
        color: ColorPalette.success,
        onTap: () => _openScreen(
          ProfitLossReportScreen(controller: _period.copy()),
        ),
      ),
      _ReportTileData(
        icon: Icons.local_shipping_outlined,
        label: strings.reportSuppliers,
        color: ColorPalette.primary,
        onTap: () => _openScreen(
          SupplierReportScreen(controller: _period.copy()),
        ),
      ),
      _ReportTileData(
        icon: Icons.assignment_return_outlined,
        label: strings.reportSaleReturns,
        color: ColorPalette.danger,
        onTap: () => _openScreen(
          SaleReturnsReportScreen(controller: _period.copy()),
        ),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: HkSpace.screenMargin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: HkSpace.gap),
            child: Text(
              strings.reportOthers,
              style: HkText.stat.copyWith(color: AppTheme.textSecondary),
            ),
          ),
          GridView.builder(
            itemCount: items.length,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: HkSpace.gap,
              crossAxisSpacing: HkSpace.gap,
              mainAxisExtent: 72,
            ),
            itemBuilder: (context, index) => _ReportTile(data: items[index]),
          ),
        ],
      ),
    );
  }
}

/// White card with a light shadow, radius 8.
class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(HkSpace.cardPadding),
      decoration: BoxDecoration(
        color: ColorPalette.surface,
        borderRadius: BorderRadius.circular(HkRadius.card),
        boxShadow: ColorPalette.cardShadow,
      ),
      child: child,
    );
  }
}

TextStyle get _caption =>
    HkText.body.copyWith(fontSize: 12, color: AppTheme.textSecondary);

/// "সাধারণ বিক্রি রিপোর্ট": a collapsible light-blue panel with one card per
/// cash-flow line, the সর্বমোট ব্যালেন্স card and the product-profit card.
class _SalesReportSection extends StatefulWidget {
  const _SalesReportSection({required this.summary});

  final BusinessReportSummary summary;

  @override
  State<_SalesReportSection> createState() => _SalesReportSectionState();
}

class _SalesReportSectionState extends State<_SalesReportSection> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final summary = widget.summary;
    final balance = summary.grandBalance;

    return Container(
      decoration: BoxDecoration(
        color: ColorPalette.blue50,
        borderRadius: BorderRadius.circular(HkRadius.card),
      ),
      child: Column(
        children: [
          Semantics(
            button: true,
            expanded: _open,
            child: InkWell(
              borderRadius: BorderRadius.circular(HkRadius.card),
              onTap: () => setState(() => _open = !_open),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: HkSpace.cardPadding,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          strings.reportSalesSection,
                          style: HkText.stat.copyWith(fontSize: 18),
                        ),
                      ),
                      AnimatedRotation(
                        turns: _open ? 0 : 0.5,
                        duration: const Duration(milliseconds: 200),
                        child: const Icon(
                          Icons.keyboard_arrow_up,
                          size: 30,
                          color: ColorPalette.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: !_open
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(
                      HkSpace.gap,
                      0,
                      HkSpace.gap,
                      HkSpace.gap,
                    ),
                    child: Column(
                      children: [
                        for (final row in summary.rows) ...[
                          _LineCard(row: row),
                          const SizedBox(height: 6),
                        ],
                        const Divider(
                          height: 13,
                          thickness: 1,
                          color: ColorPalette.gray400,
                        ),
                        _Card(
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      strings.reportBalance,
                                      style: HkText.body,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      strings.reportBalanceIn,
                                      style: _caption.copyWith(fontSize: 11),
                                    ),
                                    Text(
                                      strings.reportBalanceOut,
                                      style: _caption.copyWith(fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: HkSpace.gap),
                              _Amount(
                                value: balance,
                                color: balance < 0
                                    ? ColorPalette.danger
                                    : ColorPalette.success,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: HkSpace.gap),
                        TourTarget(
                          id: TourIds.reportProfit,
                          child: _ProfitCard(summary: summary),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Amount extends StatelessWidget {
  const _Amount({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      formatTaka(value),
      style: HkText.body.copyWith(color: color, fontWeight: FontWeight.w600),
    );
  }
}

/// One cash-flow line: title (+ grey caption) at left, cash amount at right.
class _LineCard extends StatelessWidget {
  const _LineCard({required this.row});

  final CashFlowRow row;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final parts = row.labelParts;
    return _Card(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(parts.title, style: HkText.body),
                if (parts.caption != null) ...[
                  const SizedBox(height: 2),
                  Text(parts.caption!, style: _caption),
                ],
                if (row.due > 0) ...[
                  const SizedBox(height: 2),
                  Text(
                    strings.reportOnDue(formatTaka(row.due)),
                    style: _caption,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: HkSpace.gap),
          _Amount(
            value: row.cash,
            color: row.isIncome ? ColorPalette.success : ColorPalette.danger,
          ),
        ],
      ),
    );
  }
}

/// "পন্য বিক্রি থেকে লাভ" with নগদ টাকা / বাকি / মোট columns.
class _ProfitCard extends StatelessWidget {
  const _ProfitCard({required this.summary});

  final BusinessReportSummary summary;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    Widget column(String label, double value) => Expanded(
          child: Column(
            children: [
              Text(label, style: HkText.body),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatTaka(value),
                  style: HkText.body.copyWith(
                    color:
                        value < 0 ? ColorPalette.danger : AppTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        );
    const divider = SizedBox(
      height: 40,
      child:
          VerticalDivider(width: 1, thickness: 1, color: ColorPalette.gray300),
    );

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(strings.reportProfit, style: HkText.body),
          Text(strings.reportProfitCaption, style: _caption),
          const SizedBox(height: HkSpace.cardPadding),
          Row(
            children: [
              column(strings.reportCash, summary.productCashProfit),
              divider,
              column(strings.reportDue, summary.productDueProfit),
              divider,
              column(strings.reportTotal, summary.productProfit),
            ],
          ),
        ],
      ),
    );
  }
}

/// Grey block: অন্যান্য আয় / অন্যান্য খরচ totals and their add buttons.
class _OtherIncomeExpense extends StatelessWidget {
  const _OtherIncomeExpense({
    required this.income,
    required this.expense,
    required this.onAddIncome,
    required this.onAddExpense,
  });

  final double income;
  final double expense;
  final VoidCallback onAddIncome;
  final VoidCallback onAddExpense;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    Widget total(String label, double value, Color color) => Expanded(
          child: _Card(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            child: Column(
              children: [
                Text(
                  label,
                  style: HkText.body
                      .copyWith(color: color, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                _Amount(value: value, color: color),
              ],
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.all(HkSpace.cardPadding),
      decoration: BoxDecoration(
        color: ColorPalette.gray200,
        borderRadius: BorderRadius.circular(HkRadius.card),
      ),
      child: Column(
        children: [
          Row(
            children: [
              total(strings.reportOtherIncome, income, ColorPalette.success),
              const SizedBox(width: HkSpace.cardPadding),
              total(strings.reportOtherExpense, expense, ColorPalette.danger),
            ],
          ),
          const SizedBox(height: HkSpace.cardPadding),
          Row(
            children: [
              Expanded(
                child: HkOutlinedButton(
                  label: strings.reportAddIncome,
                  icon: Icons.add_circle_outline,
                  variant: HkButtonVariant.success,
                  textStyle: HkText.body,
                  onPressed: onAddIncome,
                ),
              ),
              const SizedBox(width: HkSpace.cardPadding),
              Expanded(
                child: HkOutlinedButton(
                  label: strings.reportAddExpense,
                  icon: Icons.remove_circle_outline,
                  variant: HkButtonVariant.danger,
                  textStyle: HkText.body,
                  onPressed: onAddExpense,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReportTileData {
  const _ReportTileData({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
}

class _ReportTile extends StatelessWidget {
  const _ReportTile({required this.data});

  final _ReportTileData data;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ColorPalette.surface,
        borderRadius: BorderRadius.circular(HkRadius.card),
        boxShadow: ColorPalette.cardShadow,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(HkRadius.card),
          onTap: data.onTap,
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: HkSpace.cardPadding),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: data.color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(HkRadius.card),
                  ),
                  child: Icon(data.icon, color: data.color, size: 24),
                ),
                const SizedBox(width: HkSpace.cardPadding),
                Expanded(
                  child: Text(
                    data.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: HkText.body.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
