// Sales Book Screen (বেচা খাতা)
// Displays sales history with filtering, search, and date navigation
// Import: import 'package:wavezly/screens/sales_book_screen.dart';

import 'package:wavezly/functions/recycle_bin_confirm_dialog.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/functions/toast.dart';
import 'package:wavezly/models/sale.dart';
import 'package:wavezly/models/sale_item.dart';
import 'package:wavezly/services/pdf_export_service.dart';
import 'package:wavezly/services/receipt_printer.dart';
import 'package:wavezly/services/sales_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/date_formatter.dart';
import 'package:wavezly/widgets/sale_card.dart';
import 'package:wavezly/widgets/sale_return_sheet.dart';
import 'package:wavezly/utils/number_formatter.dart';

class SalesBookScreen extends StatefulWidget {
  const SalesBookScreen({Key? key}) : super(key: key);

  @override
  State<SalesBookScreen> createState() => _SalesBookScreenState();
}

class _SalesBookScreenState extends State<SalesBookScreen> {
  // Services
  final SalesService _salesService = SalesService();
  final PdfExportService _pdfExportService = PdfExportService();

  // Data (3-tier filtering)
  List<Sale> _allSales = [];
  List<Sale> _filteredSales = [];
  List<Sale> _displayedSales = [];
  bool _isLoading = true;

  // Date range state
  // null bounds = all-time
  DateTime? _rangeStart;
  DateTime? _rangeEnd;
  HkPeriod _period = HkPeriod.month;

  // Search state
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  // Computed totals
  double _periodTotal = 0.0;

  @override
  void initState() {
    super.initState();
    _loadSales();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _openReturnSheet(Sale sale) async {
    final refunded = await SaleReturnSheet.show(context, sale);
    if (refunded != null && mounted) {
      showTextToast('বিক্রি ফেরত সংরক্ষণ হয়েছে');
    }
  }

  Future<void> _printSale(Sale sale) async {
    showTextToast('প্রিন্ট হচ্ছে…');
    try {
      final items = (sale.id == null || sale.isQuickSale)
          ? <SaleItem>[]
          : await _salesService.getSaleItems(sale.id!);
      await ReceiptPrinter.instance.printSaleWithItems(sale, items);
    } catch (e) {
      showTextToast('প্রিন্ট ব্যর্থ হয়েছে');
    }
  }

  /// Long-press menu of a sale card: move it to the recycle bin.
  Future<void> _confirmDeleteSale(Sale item) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListTile(
          leading: const Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
          title: Text('মুছুন', style: GoogleFonts.notoSansBengali()),
          onTap: () => Navigator.pop(ctx, 'delete'),
        ),
      ),
    );
    if (action != 'delete' || !mounted || item.id == null) return;
    if (!await confirmMoveToRecycleBin(context, what: 'এই বিক্রিটি')) return;
    try {
      await _salesService.deleteSale(item.id!);
      showTextToast('রিসাইকেল বিনে রাখা হয়েছে');
      await _loadSales();
    } catch (e) {
      showTextToast('মুছে ফেলা যায়নি: $e');
    }
  }

  Future<void> _loadSales() async {
    setState(() => _isLoading = true);
    try {
      _allSales = await _salesService.getAllSales();
      _initializeDefaultDateRange();
      _applyDateRangeFilter();
      _calculatePeriodTotal();
      _applySearchFilter('');
    } catch (e) {
      showTextToast('বিক্রয় তথ্য লোড ব্যর্থ হয়েছে');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _initializeDefaultDateRange() {
    _period = HkPeriod.month;
    _setRange(HkPeriodRange.current(_period, DateTime.now()));
  }

  void _setRange(({DateTime? start, DateTime? end}) r) {
    _rangeStart = r.start;
    _rangeEnd = r.end;
  }

  void _applyDateRangeFilter() {
    final start = _rangeStart;
    final end = _rangeEnd;
    _filteredSales = _allSales.where((sale) {
      final date = sale.saleDate ?? sale.createdAt ?? DateTime.now();
      return (start == null || !date.isBefore(start)) &&
          (end == null || !date.isAfter(end));
    }).toList();
  }

  void _calculatePeriodTotal() {
    _periodTotal = _filteredSales.fold(
      0.0,
      (sum, sale) => sum + (sale.totalAmount ?? 0.0),
    );
  }

  void _applySearchFilter(String query) {
    if (query.isEmpty) {
      _displayedSales = List.from(_filteredSales);
    } else {
      final lowerQuery = query.toLowerCase();
      _displayedSales = _filteredSales.where((sale) {
        final customerMatch =
            sale.customerName?.toLowerCase().contains(lowerQuery) ?? false;
        final phoneMatch =
            sale.customerPhone?.toLowerCase().contains(lowerQuery) ?? false;
        final numberMatch =
            sale.saleNumber?.toLowerCase().contains(lowerQuery) ?? false;
        return customerMatch || phoneMatch || numberMatch;
      }).toList();
    }
  }

  void _onSearchChanged() {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      setState(() {
        _applySearchFilter(_searchController.text);
      });
    });
  }

  void _navigateDateRange(int direction) {
    final start = _rangeStart;
    if (!HkPeriodRange.canStep(_period) || start == null) return;
    setState(() {
      _setRange(HkPeriodRange.step(_period, start, direction));
      _refilter();
    });
  }

  void _refilter() {
    _applyDateRangeFilter();
    _calculatePeriodTotal();
    _applySearchFilter(_searchController.text);
  }

  Future<void> _onPeriodSelected(HkPeriod period) async {
    if (period == HkPeriod.custom) {
      final now = DateTime.now();
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: now.add(const Duration(days: 365)),
        initialDateRange: DateTimeRange(
          start: _rangeStart ?? DateTime(now.year, now.month, 1),
          end: _rangeEnd ?? now,
        ),
        builder: (context, child) => Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: ColorPalette.primary,
                  onPrimary: ColorPalette.surface,
                ),
          ),
          child: child!,
        ),
      );
      if (picked == null || !mounted) return;
      setState(() {
        _period = HkPeriod.custom;
        _rangeStart = picked.start;
        _rangeEnd = DateTime(
            picked.end.year, picked.end.month, picked.end.day, 23, 59, 59);
        _refilter();
      });
      return;
    }

    setState(() {
      _period = period;
      _setRange(HkPeriodRange.current(period, DateTime.now()));
      _refilter();
    });
  }

  String _getDateRangeText() {
    final start = _rangeStart;
    final end = _rangeEnd;
    if (start == null || end == null) {
      return AppStrings.of(context).periodAllTime;
    }
    return DateFormatter.ledgerRange(start, end);
  }

  Future<void> _handleExportToPDF() async {
    try {
      await _pdfExportService.exportSalesBook(
        sales: List<Sale>.from(_displayedSales),
        dateRangeLabel: _getDateRangeText(),
        periodTotal: _periodTotal,
      );
    } on Exception catch (error) {
      showTextToast(error.toString().replaceFirst('Exception: ', ''));
    } catch (error) {
      showTextToast('Failed to export sales PDF');
      debugPrint('Sales PDF export failed: $error');
    }
  }

  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'সাহায্য',
          style: GoogleFonts.notoSansBengali(fontWeight: FontWeight.bold),
        ),
        content: Text(
          '• তারিখ নির্বাচন করুন ফিল্টার চিপস ব্যবহার করে\n'
          '• পূর্ববর্তী/পরবর্তী সময়কাল দেখতে তীর ব্যবহার করুন\n'
          '• গ্রাহক বা রিসিপ্ট নম্বর দিয়ে অনুসন্ধান করুন\n'
          '• নতুন বিক্রয় যোগ করতে বিক্রয় পেজে যান',
          style: GoogleFonts.notoSansBengali(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'বুঝেছি',
              style: GoogleFonts.notoSansBengali(
                color: ColorPalette.tealAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        textTheme: GoogleFonts.notoSansBengaliTextTheme(
          Theme.of(context).textTheme,
        ),
      ),
      child: Scaffold(
        appBar: HkAppBar(
          title: AppStrings.of(context).salesBookTitle,
          actions: [
            HkIconButton(
              icon: Icons.picture_as_pdf_outlined,
              filled: true,
              tooltip: AppStrings.of(context).hkPdf,
              onPressed: _handleExportToPDF,
            ),
            HkIconButton(
              icon: Icons.help_outline,
              filled: true,
              tooltip: AppStrings.of(context).hkHelp,
              onPressed: _showHelpDialog,
            ),
          ],
        ),
        body: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  valueColor:
                      AlwaysStoppedAnimation<Color>(ColorPalette.primary),
                ),
              )
            : Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(HkSpace.screenMargin,
                          HkSpace.screenMargin, HkSpace.screenMargin, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          HkDateRangeBar(
                            dateRangeText: _getDateRangeText(),
                            label: AppStrings.of(context).ledgerTotalSale,
                            amount: formatTaka(_periodTotal),
                            onPrevious: HkPeriodRange.canStep(_period)
                                ? () => _navigateDateRange(-1)
                                : null,
                            onNext: HkPeriodRange.canStep(_period)
                                ? () => _navigateDateRange(1)
                                : null,
                          ),
                          // Their 48dp tap height spaces the chips.
                          HkPeriodChips(
                            selected: _period,
                            onChanged: _onPeriodSelected,
                          ),
                          const SizedBox(height: 4),
                          HkSearchField(
                            hint: AppStrings.of(context).ledgerSearchHint,
                            controller: _searchController,
                          ),
                          const SizedBox(height: HkSpace.gap),

                          _displayedSales.isEmpty
                              ? Center(
                                  child: HkEmptyState(
                                    message: AppStrings.of(context)
                                        .noTransactionsYet,
                                    screenKey: 'sell_ledger',
                                  ),
                                )
                              : Column(
                                  children: _displayedSales
                                      .map((sale) => GestureDetector(
                                            onLongPress: () =>
                                                _confirmDeleteSale(sale),
                                            child: SaleCard(
                                              sale: sale,
                                              onTap: () =>
                                                  _openReturnSheet(sale),
                                              onPrint: () => _printSale(sale),
                                            ),
                                          ))
                                      .toList(),
                                ),

                          // Bottom padding
                          const SizedBox(height: 80),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
