import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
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
      _showSnack('রিপোর্ট লোড করা যায়নি');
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
      _showSnack('PDF তৈরি করা যায়নি');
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
    return Scaffold(
      appBar: ReportHeader(
        title: 'ব্যবসার রিপোর্ট',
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
                        color: ReportColors.text,
                      ),
                    ),
                  ),
                )
              : HkIconButton(
                  icon: Icons.picture_as_pdf_outlined,
                  filled: true,
                  tooltip: 'PDF ডাউনলোড',
                  onPressed: _downloadPdf,
                ),
          HkIconButton(
            icon: Icons.help_outline,
            filled: true,
            tooltip: 'সাহায্য',
            onPressed: () => _showSnack('তারিখ ও সময়কাল বদলে হিসাব দেখুন'),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                color: ReportColors.blue,
                onRefresh: _loadReportData,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    ReportPeriodBar(
                      controller: _period,
                      onChanged: _loadReportData,
                    ),
                    const SizedBox(height: 12),
                    if (_isLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 80),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: ReportColors.blue,
                          ),
                        ),
                      )
                    else ...[
                      _buildCashFlowCard(),
                      const SizedBox(height: 16),
                      _buildProfitCard(),
                    ],
                    const SizedBox(height: 20),
                    _buildReportsGrid(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomActions(),
    );
  }

  Widget _buildCashFlowCard() {
    const headerStyle = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: ReportColors.muted,
    );
    final balance = _summary.grandBalance;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: HkSpace.screenMargin),
      child: ReportCard(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'সাধারণ বিক্রি রিপোর্ট',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: ReportColors.text,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _period.badgeLabel,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: ReportColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              color: ColorPalette.canvas,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: const Row(
                children: [
                  Expanded(flex: 10, child: SizedBox()),
                  Expanded(
                    flex: 6,
                    child: Text(
                      'নগদ টাকা',
                      textAlign: TextAlign.right,
                      style: headerStyle,
                    ),
                  ),
                  Expanded(
                    flex: 5,
                    child: Text(
                      'বাকি',
                      textAlign: TextAlign.right,
                      style: headerStyle,
                    ),
                  ),
                  Expanded(
                    flex: 6,
                    child: Text(
                      'মোট',
                      textAlign: TextAlign.right,
                      style: headerStyle,
                    ),
                  ),
                ],
              ),
            ),
            for (final row in _summary.rows) _CashFlowRowView(row: row),
            Container(
              color: ReportColors.highlight,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'সর্বমোট ব্যালেন্স',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: ReportColors.text,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          '(মোট বিক্রি + কাস্টমারের বাকির টাকা + অন্যান্য আয়) - '
                          '(মোট কেনা + সাপ্লায়ারকে বাকির টাকা + অন্যান্য খরচ)',
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.4,
                            color: ReportColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    formatTaka(balance),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: balance < 0 ? ReportColors.red : ReportColors.blue,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfitCard() {
    final profit = _summary.productProfit;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: HkSpace.screenMargin),
      child: ReportCard(
        child: ReportValueLine(
          label: 'পন্য বিক্রি থেকে লাভ',
          caption: '(বিক্রিত পণ্যের বিক্রয় - ক্রয় মূল্য)',
          value: formatTaka(profit),
          color: profit < 0 ? ReportColors.red : ReportColors.green,
          bold: true,
        ),
      ),
    );
  }

  Widget _buildReportsGrid() {
    final items = [
      _ReportTileData(
        icon: Icons.point_of_sale,
        label: 'বিক্রি রিপোর্ট',
        color: const Color(0xFF1E56D0),
        onTap: () => _openScreen(const SalesBookScreen()),
      ),
      _ReportTileData(
        icon: Icons.shopping_cart_outlined,
        label: 'কেনা রিপোর্ট',
        color: const Color(0xFFB45309),
        onTap: () => _openScreen(const PurchaseBookScreen()),
      ),
      _ReportTileData(
        icon: Icons.inventory_2_outlined,
        label: 'স্টক রিপোর্ট',
        color: const Color(0xFF1E56D0),
        onTap: () => _openScreen(const StockBookScreenV2()),
      ),
      _ReportTileData(
        icon: Icons.receipt_long_outlined,
        label: 'খরচ রিপোর্ট',
        color: ReportColors.red,
        onTap: () => _openScreen(const ExpenseListScreen()),
      ),
      _ReportTileData(
        icon: Icons.workspace_premium_outlined,
        label: 'সেরা কাস্টমার',
        color: const Color(0xFFB45309),
        onTap: () => _openScreen(
          TopCustomersReportScreen(controller: _period.copy()),
        ),
      ),
      _ReportTileData(
        icon: Icons.trending_up,
        label: 'লাভ-ক্ষতি',
        color: ReportColors.green,
        onTap: () => _openScreen(
          ProfitLossReportScreen(controller: _period.copy()),
        ),
      ),
      _ReportTileData(
        icon: Icons.local_shipping_outlined,
        label: 'সাপ্লায়ার রিপোর্ট',
        color: const Color(0xFF1E56D0),
        onTap: () => _openScreen(
          SupplierReportScreen(controller: _period.copy()),
        ),
      ),
      _ReportTileData(
        icon: Icons.assignment_return_outlined,
        label: 'বিক্রি ফেরত',
        color: const Color(0xFFC2410C),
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
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              'অন্যান্য রিপোর্ট',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: ReportColors.muted,
              ),
            ),
          ),
          GridView.builder(
            itemCount: items.length,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: 78,
            ),
            itemBuilder: (context, index) => _ReportTile(data: items[index]),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActions() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: ReportColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              Expanded(
                child: _BottomActionButton(
                  label: 'আয় যোগ করুন',
                  icon: Icons.add_circle_outline,
                  color: ReportColors.green,
                  onPressed: () => _openCashboxEntry(TransactionType.cashIn),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _BottomActionButton(
                  label: 'ব্যয় যোগ করুন',
                  icon: Icons.remove_circle_outline,
                  color: ReportColors.red,
                  onPressed: () => _openCashboxEntry(TransactionType.cashOut),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CashFlowRowView extends StatelessWidget {
  const _CashFlowRowView({required this.row});

  final CashFlowRow row;

  @override
  Widget build(BuildContext context) {
    final color = row.isIncome ? ReportColors.green : ReportColors.red;
    TextStyle valueStyle(Color c) => TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: c,
        );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFF3F4F6))),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 10,
            child: Text(
              row.label,
              style: const TextStyle(
                fontSize: 13,
                height: 1.35,
                color: ReportColors.text,
              ),
            ),
          ),
          Expanded(
            flex: 6,
            child: FittedBox(
              alignment: Alignment.centerRight,
              fit: BoxFit.scaleDown,
              child: Text(
                formatTaka(row.cash),
                style: valueStyle(color),
              ),
            ),
          ),
          Expanded(
            flex: 5,
            child: FittedBox(
              alignment: Alignment.centerRight,
              fit: BoxFit.scaleDown,
              child: Text(
                row.due == 0 ? '—' : formatTaka(row.due),
                style: valueStyle(
                  row.due == 0 ? ReportColors.muted : color,
                ),
              ),
            ),
          ),
          Expanded(
            flex: 6,
            child: FittedBox(
              alignment: Alignment.centerRight,
              fit: BoxFit.scaleDown,
              child: Text(
                formatTaka(row.total),
                style: valueStyle(color),
              ),
            ),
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
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: ReportColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: data.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: data.color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(data.icon, color: data.color, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  data.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: ReportColors.text,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomActionButton extends StatelessWidget {
  const _BottomActionButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, color: color, size: 20),
      label: FittedBox(
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        side: BorderSide(color: color, width: 1.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }
}
