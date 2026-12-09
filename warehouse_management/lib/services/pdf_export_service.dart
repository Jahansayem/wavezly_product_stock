import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:wavezly/models/customer.dart';
import 'package:wavezly/models/customer_transaction.dart';
import 'package:wavezly/models/product.dart';
import 'package:wavezly/models/purchase.dart';
import 'package:wavezly/models/sale.dart';
import 'package:wavezly/services/reports_service.dart';
import 'package:wavezly/services/user_service.dart';

class PdfExportService {
  PdfExportService({UserService? userService})
      : _userService = userService ?? UserService();

  final UserService _userService;
  final DateFormat _dateFormat = DateFormat('dd MMM yyyy');
  final DateFormat _dateTimeFormat = DateFormat('dd MMM yyyy, hh:mm a');
  final NumberFormat _currencyFormat = NumberFormat.currency(
    locale: 'en_US',
    symbol: 'Tk ',
    decimalDigits: 0,
  );

  Future<void> exportSalesBook({
    required List<Sale> sales,
    required String dateRangeLabel,
    required double periodTotal,
  }) async {
    _ensureHasRows(sales.length);

    final document = await _buildDocument(
      title: 'Sales Book',
      subtitle: 'Showing ${sales.length} sale(s) for $dateRangeLabel',
      build: (styles) => [
        _buildSummarySection(
          styles,
          entries: [
            _PdfSummaryEntry(label: 'Date Range', value: dateRangeLabel),
            _PdfSummaryEntry(label: 'Records', value: sales.length.toString()),
            _PdfSummaryEntry(
              label: 'Period Total',
              value: _formatAmount(periodTotal),
            ),
          ],
        ),
        pw.SizedBox(height: 16),
        _buildTable(
          styles,
          headers: const [
            'Date',
            'Receipt',
            'Customer',
            'Payment',
            'Status',
            'Total',
          ],
          rows: sales
              .map(
                (sale) => [
                  _formatDate(sale.saleDate ?? sale.createdAt),
                  _safeText(sale.saleNumber),
                  _safeText(sale.customerName, fallback: 'Walk-in'),
                  _safeText(sale.paymentMethod),
                  _safeText(sale.paymentStatus),
                  _formatAmount(sale.totalAmount ?? 0),
                ],
              )
              .toList(),
        ),
      ],
    );

    await _openDocument(document, 'sales-book');
  }

  Future<void> exportPurchaseBook({
    required List<Purchase> purchases,
    required String dateRangeLabel,
    required double periodTotal,
  }) async {
    _ensureHasRows(purchases.length);

    final document = await _buildDocument(
      title: 'Purchase Book',
      subtitle: 'Showing ${purchases.length} purchase(s) for $dateRangeLabel',
      build: (styles) => [
        _buildSummarySection(
          styles,
          entries: [
            _PdfSummaryEntry(label: 'Date Range', value: dateRangeLabel),
            _PdfSummaryEntry(
              label: 'Records',
              value: purchases.length.toString(),
            ),
            _PdfSummaryEntry(
              label: 'Period Total',
              value: _formatAmount(periodTotal),
            ),
          ],
        ),
        pw.SizedBox(height: 16),
        _buildTable(
          styles,
          headers: const [
            'Date',
            'Purchase No.',
            'Supplier',
            'Payment',
            'Status',
            'Total',
            'Due',
          ],
          rows: purchases
              .map(
                (purchase) => [
                  _formatDate(purchase.purchaseDate),
                  _safeText(purchase.purchaseNumber),
                  _safeText(purchase.supplierName),
                  _safeText(purchase.paymentMethod),
                  _safeText(purchase.paymentStatus),
                  _formatAmount(purchase.totalAmount),
                  _formatAmount(purchase.dueAmount),
                ],
              )
              .toList(),
        ),
      ],
    );

    await _openDocument(document, 'purchase-book');
  }

  Future<void> exportBakirKhata({
    required List<Customer> customers,
    required double toReceive,
    required double toGive,
    required double netBalance,
    required String filterLabel,
  }) async {
    _ensureHasRows(customers.length);

    final document = await _buildDocument(
      title: 'Bakir Khata',
      subtitle: 'Showing ${customers.length} record(s) for $filterLabel',
      build: (styles) => [
        _buildSummarySection(
          styles,
          entries: [
            _PdfSummaryEntry(label: 'Filter', value: filterLabel),
            _PdfSummaryEntry(
              label: 'To Receive',
              value: _formatAmount(toReceive),
            ),
            _PdfSummaryEntry(label: 'To Give', value: _formatAmount(toGive)),
            _PdfSummaryEntry(
              label: 'Net Balance',
              value: _formatAmount(netBalance),
            ),
          ],
        ),
        pw.SizedBox(height: 16),
        _buildTable(
          styles,
          headers: const [
            'Name',
            'Phone',
            'Type',
            'Balance Type',
            'Amount',
            'Last Transaction',
          ],
          rows: customers
              .map(
                (customer) => [
                  _safeText(customer.name),
                  _safeText(customer.phone),
                  _safeText(customer.customerType),
                  customer.totalDue > 0
                      ? 'Receivable'
                      : customer.totalDue < 0
                          ? 'Payable'
                          : 'Settled',
                  _formatAmount(customer.totalDue.abs()),
                  _formatDate(customer.lastTransactionDate),
                ],
              )
              .toList(),
        ),
      ],
    );

    await _openDocument(document, 'bakir-khata');
  }

  Future<void> exportDueDetails({
    required Customer customer,
    required List<CustomerTransaction> transactions,
    required String dateRangeLabel,
  }) async {
    _ensureHasRows(transactions.length);

    double totalGiven = 0;
    double totalReceived = 0;

    for (final transaction in transactions) {
      final amount = transaction.amount?.abs() ?? 0;
      if (transaction.transactionType == 'GIVEN') {
        totalGiven += amount;
      } else if (transaction.transactionType == 'RECEIVED') {
        totalReceived += amount;
      }
    }

    final document = await _buildDocument(
      title: 'Due Details',
      subtitle:
          'Showing ${transactions.length} transaction(s) for $dateRangeLabel',
      build: (styles) => [
        _buildSummarySection(
          styles,
          entries: [
            _PdfSummaryEntry(
              label: 'Customer',
              value: _safeText(customer.name),
            ),
            _PdfSummaryEntry(
              label: 'Phone',
              value: _safeText(customer.phone, fallback: 'No phone'),
            ),
            _PdfSummaryEntry(
              label: 'Current Balance',
              value: _formatAmount(customer.totalDue.abs()),
            ),
            _PdfSummaryEntry(
              label: 'Balance Type',
              value: customer.totalDue > 0
                  ? 'To Receive'
                  : customer.totalDue < 0
                      ? 'To Give'
                      : 'Settled',
            ),
            _PdfSummaryEntry(
              label: 'Total Given',
              value: _formatAmount(totalGiven),
            ),
            _PdfSummaryEntry(
              label: 'Total Received',
              value: _formatAmount(totalReceived),
            ),
          ],
        ),
        pw.SizedBox(height: 16),
        _buildTable(
          styles,
          headers: const [
            'Date',
            'Type',
            'Description',
            'Amount',
            'Balance',
          ],
          rows: transactions
              .map(
                (transaction) => [
                  _formatDate(transaction.createdAt),
                  _safeText(transaction.transactionType),
                  _safeText(transaction.description),
                  _formatAmount(transaction.amount?.abs() ?? 0),
                  transaction.balance == null
                      ? '-'
                      : _formatAmount(transaction.balance!.abs()),
                ],
              )
              .toList(),
        ),
      ],
    );

    await _openDocument(document, 'due-details');
  }

  Future<void> exportProductList({
    required List<Product> products,
    required String filterLabel,
  }) async {
    _ensureHasRows(products.length);

    final document = await _buildDocument(
      title: 'Product List',
      subtitle: 'Showing ${products.length} product(s) for $filterLabel',
      build: (styles) => [
        _buildSummarySection(
          styles,
          entries: [
            _PdfSummaryEntry(label: 'Filter', value: filterLabel),
            _PdfSummaryEntry(
              label: 'Products',
              value: products.length.toString(),
            ),
          ],
        ),
        pw.SizedBox(height: 16),
        _buildTable(
          styles,
          headers: const [
            'Name',
            'Group',
            'Stock',
            'Sale Price',
            'Cost',
            'Barcode',
          ],
          rows: products
              .map(
                (product) => [
                  _safeText(product.name),
                  _safeText(product.group),
                  (product.quantity ?? 0).toString(),
                  _formatAmount(product.salePrice ?? 0),
                  _formatAmount(product.cost ?? 0),
                  _safeText(product.barcode),
                ],
              )
              .toList(),
        ),
      ],
    );

    await _openDocument(document, 'product-list');
  }

  /// Cash-flow business report (ব্যবসার রিপোর্ট) for one period.
  Future<void> exportBusinessReport({
    required BusinessReportSummary summary,
    required String dateRangeLabel,
  }) async {
    // Labels stay in English like the other exports: the pdf package does
    // not shape Bangla conjuncts reliably.
    const labels = [
      'Cash sales (excluding customer due)',
      'Due collected from customers',
      'Other income',
      'Cash purchases (excluding supplier due)',
      'Due paid to suppliers',
      'Other expenses',
    ];
    final rows = summary.rows;

    final document = await _buildDocument(
      title: 'Business Report',
      subtitle: 'Cash flow for $dateRangeLabel',
      build: (styles) => [
        _buildSummarySection(
          styles,
          entries: [
            _PdfSummaryEntry(label: 'Period', value: dateRangeLabel),
            _PdfSummaryEntry(
              label: 'Grand Balance',
              value: _formatAmount(summary.grandBalance),
            ),
            _PdfSummaryEntry(
              label: 'Profit from Product Sales',
              value: _formatAmount(summary.productProfit),
            ),
          ],
        ),
        pw.SizedBox(height: 16),
        _buildTable(
          styles,
          headers: const ['Item', 'Cash', 'Due', 'Total'],
          rows: [
            for (var i = 0; i < rows.length; i++)
              [
                '${rows[i].isIncome ? '(+)' : '(-)'} ${labels[i]}',
                _formatAmount(rows[i].cash),
                rows[i].due == 0 ? '-' : _formatAmount(rows[i].due),
                _formatAmount(rows[i].total),
              ],
            [
              'Grand Balance',
              _formatAmount(summary.grandBalance),
              '',
              '',
            ],
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Text(
          'Grand Balance = (Cash sales + Due collected + Other income) - '
          '(Cash purchases + Due paid to suppliers + Other expenses)',
          style: styles.metaStyle,
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          'Profit from product sales = sale price - buy price of the items sold.',
          style: styles.metaStyle,
        ),
      ],
    );

    await _openDocument(document, 'business-report');
  }

  Future<pw.Document> _buildDocument({
    required String title,
    required String subtitle,
    required List<pw.Widget> Function(_PdfStyles styles) build,
  }) async {
    final styles = await _loadStyles();
    final shopName = await _loadShopName();
    final generatedAt = _dateTimeFormat.format(DateTime.now());
    final document = pw.Document(
      title: title,
      author: shopName,
      creator: 'Wavezly',
      subject: title,
    );

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        theme: pw.ThemeData.withFont(
          base: styles.baseFont,
          bold: styles.boldFont,
        ),
        build: (context) => [
          pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 12),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.grey300),
              ),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  shopName,
                  style: styles.titleStyle,
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  title,
                  style: styles.sectionTitleStyle,
                ),
                pw.SizedBox(height: 2),
                pw.Text(subtitle, style: styles.metaStyle),
                pw.SizedBox(height: 2),
                pw.Text(
                  'Generated: $generatedAt',
                  style: styles.metaStyle,
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          ...build(styles),
        ],
      ),
    );

    return document;
  }

  pw.Widget _buildSummarySection(
    _PdfStyles styles, {
    required List<_PdfSummaryEntry> entries,
  }) {
    return pw.Wrap(
      spacing: 12,
      runSpacing: 12,
      children: entries
          .map(
            (entry) => pw.Container(
              width: 240,
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#F8FAFC'),
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border.all(color: PdfColors.grey300),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(entry.label, style: styles.metaStyle),
                  pw.SizedBox(height: 4),
                  pw.Text(entry.value, style: styles.valueStyle),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  pw.Widget _buildTable(
    _PdfStyles styles, {
    required List<String> headers,
    required List<List<String>> rows,
  }) {
    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: rows,
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
      headerStyle: styles.tableHeaderStyle,
      cellStyle: styles.tableCellStyle,
      headerAlignment: pw.Alignment.centerLeft,
      cellAlignment: pw.Alignment.centerLeft,
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      oddRowDecoration: const pw.BoxDecoration(color: PdfColors.white),
      rowDecoration: const pw.BoxDecoration(color: PdfColors.grey50),
    );
  }

  Future<_PdfStyles> _loadStyles() async {
    try {
      final baseFont = await PdfGoogleFonts.notoSansBengaliRegular();
      final boldFont = await PdfGoogleFonts.notoSansBengaliBold();
      return _PdfStyles(
        baseFont: baseFont,
        boldFont: boldFont,
      );
    } catch (_) {
      return _PdfStyles(
        baseFont: pw.Font.helvetica(),
        boldFont: pw.Font.helveticaBold(),
      );
    }
  }

  Future<String> _loadShopName() async {
    try {
      return await _userService.getShopNameWithFallback();
    } catch (_) {
      return 'Halkhata';
    }
  }

  Future<void> _openDocument(pw.Document document, String filePrefix) async {
    final timestamp = DateFormat('yyyyMMdd-HHmmss').format(DateTime.now());
    await Printing.layoutPdf(
      name: '$filePrefix-$timestamp.pdf',
      onLayout: (format) async => document.save(),
    );
  }

  void _ensureHasRows(int count) {
    if (count == 0) {
      throw Exception('No data available to export.');
    }
  }

  String _formatAmount(double amount) {
    return _currencyFormat.format(amount);
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '-';
    return _dateFormat.format(date);
  }

  String _safeText(String? value, {String fallback = '-'}) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return fallback;
    }
    return trimmed;
  }
}

class _PdfStyles {
  _PdfStyles({
    required this.baseFont,
    required this.boldFont,
  });

  final pw.Font baseFont;
  final pw.Font boldFont;

  pw.TextStyle get titleStyle => pw.TextStyle(
        font: boldFont,
        fontSize: 18,
      );

  pw.TextStyle get sectionTitleStyle => pw.TextStyle(
        font: boldFont,
        fontSize: 14,
      );

  pw.TextStyle get metaStyle => pw.TextStyle(
        font: baseFont,
        fontSize: 9,
        color: PdfColors.grey700,
      );

  pw.TextStyle get valueStyle => pw.TextStyle(
        font: boldFont,
        fontSize: 11,
      );

  pw.TextStyle get tableHeaderStyle => pw.TextStyle(
        font: boldFont,
        fontSize: 9,
      );

  pw.TextStyle get tableCellStyle => pw.TextStyle(
        font: baseFont,
        fontSize: 9,
      );
}

class _PdfSummaryEntry {
  const _PdfSummaryEntry({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;
}
