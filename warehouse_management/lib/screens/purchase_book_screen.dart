// Purchase Book Screen (কেনা খাতা)
// Displays purchase history with filtering, search, and date navigation
// Import: import 'package:wavezly/screens/purchase_book_screen.dart';

import 'package:wavezly/functions/recycle_bin_confirm_dialog.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/functions/toast.dart';
import 'package:wavezly/models/purchase.dart';
import 'package:wavezly/screens/purchase_details_screen.dart';
import 'package:wavezly/screens/select_product_buying_screen.dart';
import 'package:wavezly/services/pdf_export_service.dart';
import 'package:wavezly/services/purchase_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/date_formatter.dart';
import 'package:wavezly/widgets/purchase_card.dart';
import 'package:wavezly/widgets/ledger/ledger_date_total_card.dart';
import 'package:wavezly/widgets/ledger/ledger_filter_chips.dart';

class PurchaseBookScreen extends StatefulWidget {
  const PurchaseBookScreen({Key? key}) : super(key: key);

  @override
  State<PurchaseBookScreen> createState() => _PurchaseBookScreenState();
}

class _PurchaseBookScreenState extends State<PurchaseBookScreen> {
  // Services
  final PurchaseService _purchaseService = PurchaseService();
  final PdfExportService _pdfExportService = PdfExportService();

  // Data (3-tier filtering)
  List<Purchase> _allPurchases = [];
  List<Purchase> _filteredPurchases = [];
  List<Purchase> _displayedPurchases = [];
  bool _isLoading = true;

  // Date range state
  DateTime _rangeStart = DateTime.now();
  DateTime _rangeEnd = DateTime.now();
  String _selectedPeriod = 'month';

  // Search state
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  // Computed totals
  double _periodTotal = 0.0;

  @override
  void initState() {
    super.initState();
    _loadPurchases();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  /// Long-press menu of a purchase card: move it to the recycle bin.
  Future<void> _confirmDeletePurchase(Purchase item) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListTile(
          leading: const Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
          title: Text('মুছুন', style: GoogleFonts.anekBangla()),
          onTap: () => Navigator.pop(ctx, 'delete'),
        ),
      ),
    );
    if (action != 'delete' || !mounted || item.id == null) return;
    if (!await confirmMoveToRecycleBin(context, what: 'এই কেনাটি')) return;
    try {
      await _purchaseService.deletePurchase(item.id!);
      showTextToast('রিসাইকেল বিনে রাখা হয়েছে');
      await _loadPurchases();
    } catch (e) {
      showTextToast('মুছে ফেলা যায়নি: $e');
    }
  }

  Future<void> _loadPurchases() async {
    setState(() => _isLoading = true);
    try {
      _allPurchases = await _purchaseService.getAllPurchases();
      _initializeDefaultDateRange();
      _applyDateRangeFilter();
      _calculatePeriodTotal();
      _applySearchFilter('');
    } catch (e, stackTrace) {
      print('❌ [PurchaseBookScreen] Load failed: $e');
      print('Stack trace: $stackTrace');
      showTextToast('ক্রয় তথ্য লোড ব্যর্থ হয়েছে');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _initializeDefaultDateRange() {
    final now = DateTime.now();
    _rangeStart = DateTime(now.year, now.month, 1);
    _rangeEnd = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
    _selectedPeriod = 'month';
  }

  void _applyDateRangeFilter() {
    _filteredPurchases = _allPurchases.where((purchase) {
      return purchase.purchaseDate.isAfter(_rangeStart) &&
          purchase.purchaseDate.isBefore(_rangeEnd);
    }).toList();
  }

  void _calculatePeriodTotal() {
    _periodTotal = _filteredPurchases.fold(
      0.0,
      (sum, purchase) => sum + purchase.totalAmount,
    );
  }

  void _applySearchFilter(String query) {
    if (query.isEmpty) {
      _displayedPurchases = List.from(_filteredPurchases);
    } else {
      final lowerQuery = query.toLowerCase();
      _displayedPurchases = _filteredPurchases.where((purchase) {
        final supplierMatch =
            purchase.supplierName?.toLowerCase().contains(lowerQuery) ?? false;
        final numberMatch =
            purchase.purchaseNumber?.toLowerCase().contains(lowerQuery) ??
                false;
        return supplierMatch || numberMatch;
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
    // direction: -1 for previous, 1 for next
    if (_selectedPeriod == 'custom') return;

    switch (_selectedPeriod) {
      case 'day':
        _rangeStart = _rangeStart.add(Duration(days: direction));
        _rangeEnd = DateTime(
          _rangeStart.year,
          _rangeStart.month,
          _rangeStart.day,
          23,
          59,
          59,
        );
        break;
      case 'week':
        _rangeStart = _rangeStart.add(Duration(days: 7 * direction));
        _rangeEnd = _rangeStart
            .add(const Duration(days: 6, hours: 23, minutes: 59, seconds: 59));
        break;
      case 'month':
        final newMonth = _rangeStart.month + direction;
        final newYear = newMonth < 1
            ? _rangeStart.year - 1
            : newMonth > 12
                ? _rangeStart.year + 1
                : _rangeStart.year;
        final adjustedMonth = newMonth < 1
            ? 12
            : newMonth > 12
                ? 1
                : newMonth;
        _rangeStart = DateTime(newYear, adjustedMonth, 1);
        _rangeEnd = DateTime(newYear, adjustedMonth + 1, 0, 23, 59, 59);
        break;
      case 'year':
        _rangeStart = DateTime(_rangeStart.year + direction, 1, 1);
        _rangeEnd = DateTime(_rangeStart.year, 12, 31, 23, 59, 59);
        break;
    }

    _applyDateRangeFilter();
    _calculatePeriodTotal();
    _applySearchFilter(_searchController.text);
    setState(() {});
  }

  Future<void> _onPeriodSelected(String period) async {
    if (period == 'custom') {
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime.now().add(const Duration(days: 365)),
        initialDateRange: DateTimeRange(start: _rangeStart, end: _rangeEnd),
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.light(
                primary: ColorPalette.tealAccent,
                onPrimary: ColorPalette.white,
                surface: ColorPalette.white,
                onSurface: ColorPalette.gray800,
              ),
            ),
            child: child!,
          );
        },
      );

      if (picked != null) {
        setState(() {
          _rangeStart = picked.start;
          _rangeEnd = DateTime(
            picked.end.year,
            picked.end.month,
            picked.end.day,
            23,
            59,
            59,
          );
          _selectedPeriod = 'custom';
          _applyDateRangeFilter();
          _calculatePeriodTotal();
          _applySearchFilter(_searchController.text);
        });
      }
      return;
    }

    setState(() {
      _selectedPeriod = period;
      final now = DateTime.now();

      switch (period) {
        case 'day':
          _rangeStart = DateTime(now.year, now.month, now.day);
          _rangeEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
          break;
        case 'week':
          _rangeStart = now.subtract(const Duration(days: 6));
          _rangeEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
          break;
        case 'month':
          _rangeStart = DateTime(now.year, now.month, 1);
          _rangeEnd = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
          break;
        case 'year':
          _rangeStart = DateTime(now.year, 1, 1);
          _rangeEnd = DateTime(now.year, 12, 31, 23, 59, 59);
          break;
      }

      _applyDateRangeFilter();
      _calculatePeriodTotal();
      _applySearchFilter(_searchController.text);
    });
  }

  String _getDateRangeText() {
    final startDay = DateFormatter.getBengaliDay(_rangeStart.day);
    final startMonth = DateFormatter.getBengaliMonth(_rangeStart.month);
    final startYear =
        DateFormatter.getBengaliYear(_rangeStart.year).substring(2);

    final endDay = DateFormatter.getBengaliDay(_rangeEnd.day);
    final endMonth = DateFormatter.getBengaliMonth(_rangeEnd.month);
    final endYear = DateFormatter.getBengaliYear(_rangeEnd.year).substring(2);

    return '$startDay $startMonth, $startYear - $endDay $endMonth, $endYear';
  }

  Future<void> _handleExportToPDF() async {
    try {
      await _pdfExportService.exportPurchaseBook(
        purchases: List<Purchase>.from(_displayedPurchases),
        dateRangeLabel: _getDateRangeText(),
        periodTotal: _periodTotal,
      );
    } on Exception catch (error) {
      showTextToast(error.toString().replaceFirst('Exception: ', ''));
    } catch (error) {
      showTextToast('Failed to export purchase PDF');
      debugPrint('Purchase PDF export failed: $error');
    }
  }

  void _exportToPDF() {
    showTextToast('PDF রপ্তানি শীঘ্রই আসছে!');
  }

  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'সাহায্য',
          style: GoogleFonts.anekBangla(fontWeight: FontWeight.bold),
        ),
        content: Text(
          '• তারিখ নির্বাচন করুন ফিল্টার চিপস ব্যবহার করে\n'
          '• পূর্ববর্তী/পরবর্তী সময়কাল দেখতে তীর ব্যবহার করুন\n'
          '• বিক্রেতা বা রিসিপ্ট নম্বর দিয়ে অনুসন্ধান করুন\n'
          '• নতুন কেনাকাটা যোগ করতে + বাটন চাপুন',
          style: GoogleFonts.anekBangla(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'বুঝেছি',
              style: GoogleFonts.anekBangla(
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
        textTheme: GoogleFonts.anekBanglaTextTheme(
          Theme.of(context).textTheme,
        ),
      ),
      child: Scaffold(
        backgroundColor: ColorPalette.gray50,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 4,
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  ColorPalette.offerYellowStart,
                  ColorPalette.offerYellowEnd,
                ],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: ColorPalette.gray900),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            AppStrings.of(context).purchaseBookTitle,
            style: GoogleFonts.anekBangla(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: ColorPalette.gray900,
            ),
          ),
          actions: [
            IconButton(
              icon:
                  const Icon(Icons.picture_as_pdf, color: ColorPalette.gray900),
              onPressed: _handleExportToPDF,
              tooltip: 'Export PDF',
            ),
            IconButton(
              icon: const Icon(Icons.help_outline, color: ColorPalette.gray900),
              onPressed: _showHelpDialog,
              tooltip: 'Help',
            ),
          ],
        ),
        body: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  valueColor:
                      AlwaysStoppedAnimation<Color>(ColorPalette.tealAccent),
                ),
              )
            : Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Date Total Card (using shared component)
                          LedgerDateTotalCard(
                            dateRange: _getDateRangeText(),
                            total: _periodTotal,
                            totalLabel: 'মোট কেনা',
                            onPrevious: () => _navigateDateRange(-1),
                            onNext: () => _navigateDateRange(1),
                            enableNavigation: _selectedPeriod != 'custom',
                          ),

                          const SizedBox(height: 16),

                          // Filter Chips (using shared component)
                          LedgerFilterChips(
                            selectedPeriod: _selectedPeriod,
                            onPeriodSelected: _onPeriodSelected,
                          ),

                          const SizedBox(height: 16),

                          // Search Bar
                          Container(
                            decoration: BoxDecoration(
                              color: ColorPalette.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: ColorPalette.tealAccent.withOpacity(0.3),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.03),
                                  offset: const Offset(0, 1),
                                  blurRadius: 2,
                                ),
                              ],
                            ),
                            child: TextField(
                              controller: _searchController,
                              style: GoogleFonts.anekBangla(
                                fontSize: 14,
                                color: ColorPalette.gray900,
                              ),
                              decoration: InputDecoration(
                                hintText:
                                    'অনুসন্ধান করুন (নাম, মোবাইল, রিসিপ্ট)',
                                hintStyle: GoogleFonts.anekBangla(
                                  fontSize: 14,
                                  color: ColorPalette.gray500,
                                ),
                                prefixIcon: Icon(
                                  Icons.search,
                                  color: ColorPalette.tealAccent,
                                  size: 20,
                                ),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),

                          // Purchase Cards List
                          _displayedPurchases.isEmpty
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(32),
                                    child: Column(
                                      children: [
                                        Icon(
                                          Icons.receipt_long,
                                          size: 64,
                                          color: ColorPalette.gray300,
                                        ),
                                        const SizedBox(height: 16),
                                        Text(
                                          'কোন কেনা পাওয়া যায়নি',
                                          style: GoogleFonts.anekBangla(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w500,
                                            color: ColorPalette.gray500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : Column(
                                  children: _displayedPurchases
                                      .map((purchase) => GestureDetector(
                                          onLongPress: () =>
                                              _confirmDeletePurchase(purchase),
                                          child: PurchaseCard(
                                            purchase: purchase,
                                            onTap: () {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      PurchaseDetailsScreen(
                                                          purchase: purchase),
                                                ),
                                              );
                                            },
                                          )))
                                      .toList(),
                                ),

                          // Bottom padding for FAB clearance
                          const SizedBox(height: 80),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
        floatingActionButton: FloatingActionButton(
          onPressed: () async {
            final result = await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const SelectProductBuyingScreen(),
              ),
            );
            if (result == true) {
              _loadPurchases(); // Refresh list after purchase
            }
          },
          backgroundColor: ColorPalette.tealAccent,
          child: const Icon(Icons.add, color: ColorPalette.white),
        ),
      ),
    );
  }
}
