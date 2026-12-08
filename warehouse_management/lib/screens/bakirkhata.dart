import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:wavezly/models/customer.dart';
import 'package:wavezly/services/customer_service.dart';
import 'package:wavezly/services/pdf_export_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/widgets/bakir_khata/bakir_summary_card.dart';
import 'package:wavezly/widgets/bakir_khata/bakir_search_filter_bar.dart';
import 'package:wavezly/widgets/bakir_khata/bakir_counts_row.dart';
import 'package:wavezly/widgets/bakir_khata/bakir_customer_list_item.dart';
import 'package:wavezly/widgets/bakir_khata/bakir_bottom_cta.dart';
import 'package:wavezly/screens/new_customer_page.dart';
import 'package:wavezly/screens/dynamic_due_details_screen.dart';

class CustomersPage extends StatefulWidget {
  const CustomersPage({super.key});

  @override
  _CustomersPageState createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
  final CustomerService _customerService = CustomerService();
  final PdfExportService _pdfExportService = PdfExportService();
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'all'; // 'all', 'receive', 'give'
  String _selectedSort =
      'name_asc'; // 'due_high_to_low', 'due_low_to_high', 'name_asc', 'recent_txn'
  Stream<List<Customer>>? _customersStream;

  @override
  void initState() {
    super.initState();
    // Initialize single customers stream (reused across all StreamBuilders)
    _customersStream = _customerService.getAllCustomers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Compute summary from customer list (no separate fetch needed)
  Map<String, double> _computeSummary(List<Customer> customers) {
    double toReceive = 0.0;
    double toGive = 0.0;

    for (var customer in customers) {
      if (customer.totalDue > 0) {
        toReceive += customer.totalDue;
      } else {
        toGive += customer.totalDue.abs();
      }
    }

    return {
      'toReceive': toReceive,
      'toGive': toGive,
      'netTotal': toGive - toReceive,
    };
  }

  List<Customer> _applyFilters(List<Customer> customers) {
    var filtered = customers;

    // Search
    if (_searchController.text.isNotEmpty) {
      final query = _searchController.text.toLowerCase();
      filtered = filtered
          .where((c) =>
              (c.name ?? '').toLowerCase().contains(query) ||
              (c.phone ?? '').contains(query))
          .toList();
    }

    // Filter by type
    switch (_selectedFilter) {
      case 'receive':
        filtered = filtered.where((c) => c.hasReceivable).toList();
        break;
      case 'give':
        filtered = filtered.where((c) => c.hasPayable).toList();
        break;
    }

    // Apply sorting
    switch (_selectedSort) {
      case 'due_high_to_low':
        filtered.sort((a, b) => b.totalDue.abs().compareTo(a.totalDue.abs()));
        break;
      case 'due_low_to_high':
        filtered.sort((a, b) => a.totalDue.abs().compareTo(b.totalDue.abs()));
        break;
      case 'name_asc':
        filtered.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
        break;
      case 'recent_txn':
        filtered.sort((a, b) {
          final aDate = a.lastTransactionDate;
          final bDate = b.lastTransactionDate;
          if (aDate == null && bDate == null) return 0;
          if (aDate == null) return 1; // null dates go to the end
          if (bDate == null) return -1;
          return bDate.compareTo(aDate); // most recent first
        });
        break;
    }

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: isDark ? ColorPalette.gray900 : ColorPalette.gray100,
        body: Stack(
          children: [
            CustomScrollView(
              slivers: [
                _buildStickyHeader(isDark),
                _buildSummarySection(),
                _buildStickySearchBar(isDark),
                _buildCountsSection(),
                _buildCustomerList(),
              ],
            ),
            // Bottom CTA
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: BakirBottomCTA(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const NewCustomerPage(),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Sticky header with gradient
  Widget _buildStickyHeader(bool isDark) {
    return SliverAppBar(
      pinned: true,
      elevation: 2,
      toolbarHeight: 64,
      backgroundColor: Colors.transparent,
      automaticallyImplyLeading: false,
      flexibleSpace: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? [
                    ColorPalette.bakirHeaderStartDark,
                    ColorPalette.bakirHeaderEndDark,
                  ]
                : [
                    ColorPalette.bakirHeaderStart,
                    ColorPalette.bakirHeaderEnd,
                  ],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.black87),
                  onPressed: () => Navigator.pop(context),
                  padding: const EdgeInsets.all(8),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'বাকির খাতা',
                    style: GoogleFonts.hindSiliguri(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                _buildPDFButton(),
                _buildHelpButton(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // PDF export button
  Widget _buildPDFButton() {
    return InkWell(
      onTap: _exportToPdfDocument,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.picture_as_pdf, size: 20, color: Colors.black87),
            const SizedBox(height: 2),
            Text(
              'PDF',
              style: GoogleFonts.hindSiliguri(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportToPdfDocument() async {
    try {
      final snapshot = await _customersStream?.first;
      if (snapshot == null || snapshot.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No customers available to export.'),
            backgroundColor: ColorPalette.nileBlue,
          ),
        );
        return;
      }

      final filteredCustomers = _applyFilters(snapshot);
      final summary = _computeSummary(filteredCustomers);
      final filterLabel = [
        if (_searchController.text.trim().isNotEmpty)
          'Search: ${_searchController.text.trim()}',
        'Filter: $_selectedFilter',
        'Sort: $_selectedSort',
      ].join(' | ');

      await _pdfExportService.exportBakirKhata(
        customers: filteredCustomers,
        toReceive: summary['toReceive'] ?? 0,
        toGive: summary['toGive'] ?? 0,
        netBalance: summary['netTotal'] ?? 0,
        filterLabel: filterLabel,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error exporting PDF: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Help button
  Widget _buildHelpButton() {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      child: Material(
        color: ColorPalette.bakirHelpBlue,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: _showHelpDialog,
          customBorder: const CircleBorder(),
          child: Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            child:
                const Icon(Icons.help_outline, color: Colors.white, size: 18),
          ),
        ),
      ),
    );
  }

  // Summary section
  Widget _buildSummarySection() {
    return SliverToBoxAdapter(
      child: StreamBuilder<List<Customer>>(
        stream: _customersStream,
        builder: (context, snapshot) {
          final summary = snapshot.hasData
              ? _computeSummary(snapshot.data!)
              : {'toReceive': 0.0, 'toGive': 0.0, 'netTotal': 0.0};

          return BakirSummaryCard(
            toReceive: summary['toReceive']!,
            toGive: summary['toGive']!,
            netTotal: summary['netTotal']!,
            onHistoryTap: _showHistorySheet,
          );
        },
      ),
    );
  }

  // Sticky search bar
  Widget _buildStickySearchBar(bool isDark) {
    return SliverPersistentHeader(
      pinned: true,
      delegate: SearchBarDelegate(
        height: 64,
        child: BakirSearchFilterBar(
          searchController: _searchController,
          onFilterTap: _showFilterSortSheet,
          onSortTap: _showFilterSortSheet,
          onSearchChanged: (_) => setState(() {}),
        ),
      ),
    );
  }

  // Counts section
  Widget _buildCountsSection() {
    return SliverToBoxAdapter(
      child: StreamBuilder<List<Customer>>(
        stream: _customersStream,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const SizedBox.shrink();
          }

          final customers = _applyFilters(snapshot.data!);
          final customerCount =
              customers.where((c) => c.customerType == 'customer').length;
          final supplierCount =
              customers.where((c) => c.customerType == 'supplier').length;
          final employeeCount =
              customers.where((c) => c.customerType == 'employee').length;
          final receivableCount =
              customers.where((c) => c.hasReceivable).length;
          final payableCount = customers.where((c) => c.hasPayable).length;

          return BakirCountsRow(
            customerCount: customerCount,
            supplierCount: supplierCount,
            employeeCount: employeeCount,
            receivableCount: receivableCount,
            payableCount: payableCount,
          );
        },
      ),
    );
  }

  // Customer list
  Widget _buildCustomerList() {
    return StreamBuilder<List<Customer>>(
      stream: _customersStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SliverFillRemaining(
            child: Center(
              child: CircularProgressIndicator(
                color: ColorPalette.bakirButtonBlue,
              ),
            ),
          );
        }

        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return SliverFillRemaining(child: _buildEmptyState());
        }

        final filteredCustomers = _applyFilters(snapshot.data!);

        if (filteredCustomers.isEmpty) {
          return SliverFillRemaining(
            child: Center(
              child: Text(
                'কোনো ফলাফল পাওয়া যায়নি',
                style: GoogleFonts.hindSiliguri(
                  fontSize: 16,
                  color: ColorPalette.gray500,
                ),
              ),
            ),
          );
        }

        return SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              return BakirCustomerListItem(
                customer: filteredCustomers[index],
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => DynamicDueDetailsScreen(
                        customer: filteredCustomers[index],
                      ),
                    ),
                  );
                },
              );
            },
            childCount: filteredCustomers.length,
          ),
        );
      },
    );
  }

  // Empty state
  Widget _buildEmptyState() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.people_outline,
            size: 80,
            color: isDark ? ColorPalette.gray600 : ColorPalette.gray400,
          ),
          const SizedBox(height: 16),
          Text(
            'এখনও কোনো বাকি নেই',
            style: GoogleFonts.hindSiliguri(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: isDark ? ColorPalette.gray400 : ColorPalette.gray700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'নতুন বাকি যোগ করতে নিচে ক্লিক করুন',
            style: GoogleFonts.hindSiliguri(
              fontSize: 14,
              color: isDark ? ColorPalette.gray500 : ColorPalette.gray500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value, Color? indicatorColor) {
    final isSelected = _selectedFilter == value;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? (indicatorColor ?? ColorPalette.nileBlue).withOpacity(0.1)
              : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? (indicatorColor ?? ColorPalette.nileBlue)
                : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (indicatorColor != null && !isSelected) ...[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: indicatorColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: indicatorColor ?? ColorPalette.nileBlue,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Show help dialog
  void _showHelpDialog() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDark ? ColorPalette.gray800 : Colors.white,
        title: Text(
          'কীভাবে ব্যবহার করবেন',
          style: GoogleFonts.hindSiliguri(
            fontWeight: FontWeight.w600,
            fontSize: 18,
            color: isDark ? ColorPalette.gray100 : ColorPalette.gray900,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHelpItem(
                icon: Icons.search,
                title: 'খুঁজুন',
                description: 'নাম বা ফোন নম্বর দিয়ে খুঁজুন',
                isDark: isDark,
              ),
              const SizedBox(height: 12),
              _buildHelpItem(
                icon: Icons.tune,
                title: 'ফিল্টার ও সাজান',
                description:
                    'পাবো/দিবো দিয়ে ফিল্টার করুন এবং বাকি, নাম বা লেনদেন অনুযায়ী সাজান',
                isDark: isDark,
              ),
              const SizedBox(height: 12),
              _buildHelpItem(
                icon: Icons.history,
                title: 'ইতিহাস',
                description: 'সকল গ্রাহকের সাম্প্রতিক লেনদেন দেখুন',
                isDark: isDark,
              ),
              const SizedBox(height: 12),
              _buildHelpItem(
                icon: Icons.person,
                title: 'বিস্তারিত তথ্য',
                description:
                    'যেকোনো গ্রাহক কার্ডে ক্লিক করে সম্পূর্ণ লেনদেনের ইতিহাস দেখুন',
                isDark: isDark,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'বুঝেছি',
              style: GoogleFonts.hindSiliguri(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHelpItem({
    required IconData icon,
    required String title,
    required String description,
    required bool isDark,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: ColorPalette.bakirButtonBlue),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.hindSiliguri(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: isDark ? ColorPalette.gray200 : ColorPalette.gray900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: GoogleFonts.hindSiliguri(
                  fontSize: 13,
                  color: isDark ? ColorPalette.gray400 : ColorPalette.gray600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Show filter and sort bottom sheet
  void _showFilterSortSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? ColorPalette.gray800 : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setBottomSheetState) => Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ফিল্টার ও সাজান',
                style: GoogleFonts.hindSiliguri(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: isDark ? ColorPalette.gray100 : ColorPalette.gray900,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'ফিল্টার',
                style: GoogleFonts.hindSiliguri(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                  color: isDark ? ColorPalette.gray400 : ColorPalette.gray500,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  _buildBottomSheetChip(
                      'সব', 'all', null, setBottomSheetState, isDark),
                  _buildBottomSheetChip(
                      'পাবো',
                      'receive',
                      ColorPalette.bakirReceiveRedText,
                      setBottomSheetState,
                      isDark),
                  _buildBottomSheetChip(
                      'দিবো',
                      'give',
                      ColorPalette.bakirGiveGreenText,
                      setBottomSheetState,
                      isDark),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                'সাজান',
                style: GoogleFonts.hindSiliguri(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                  color: isDark ? ColorPalette.gray400 : ColorPalette.gray500,
                ),
              ),
              const SizedBox(height: 12),
              _buildSortOption('বাকি: বেশি থেকে কম', 'due_high_to_low',
                  setBottomSheetState, isDark),
              _buildSortOption('বাকি: কম থেকে বেশি', 'due_low_to_high',
                  setBottomSheetState, isDark),
              _buildSortOption(
                  'নাম: ক থেকে ঞ', 'name_asc', setBottomSheetState, isDark),
              _buildSortOption('সাম্প্রতিক লেনদেন', 'recent_txn',
                  setBottomSheetState, isDark),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ColorPalette.bakirButtonBlue,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'প্রয়োগ করুন',
                    style: GoogleFonts.hindSiliguri(
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomSheetChip(String label, String value, Color? color,
      StateSetter setBottomSheetState, bool isDark) {
    final isSelected = _selectedFilter == value;
    return GestureDetector(
      onTap: () {
        setState(() => _selectedFilter = value);
        setBottomSheetState(() {});
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? (color ?? ColorPalette.bakirButtonBlue).withOpacity(0.1)
              : (isDark ? ColorPalette.gray700 : ColorPalette.gray100),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? (color ?? ColorPalette.bakirButtonBlue)
                : Colors.transparent,
            width: 2,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.hindSiliguri(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected
                ? (color ?? ColorPalette.bakirButtonBlue)
                : (isDark ? ColorPalette.gray300 : ColorPalette.gray700),
          ),
        ),
      ),
    );
  }

  Widget _buildSortOption(String label, String value,
      StateSetter setBottomSheetState, bool isDark) {
    final isSelected = _selectedSort == value;
    return GestureDetector(
      onTap: () {
        setState(() => _selectedSort = value);
        setBottomSheetState(() {});
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? ColorPalette.bakirButtonBlue.withOpacity(0.1)
              : (isDark ? ColorPalette.gray700 : ColorPalette.gray100),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color:
                isSelected ? ColorPalette.bakirButtonBlue : Colors.transparent,
            width: 2,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: GoogleFonts.hindSiliguri(
                  fontSize: 14,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isDark ? ColorPalette.gray200 : ColorPalette.gray900,
                ),
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check_circle,
                color: ColorPalette.bakirButtonBlue,
                size: 20,
              ),
          ],
        ),
      ),
    );
  }

  // Show history bottom sheet
  void _showHistorySheet() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    try {
      final transactions =
          await _customerService.getRecentTransactions(limit: 50);

      if (!mounted) return;

      if (transactions.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'কোনো লেনদেন পাওয়া যায়নি',
              style: GoogleFonts.hindSiliguri(),
            ),
            backgroundColor: ColorPalette.bakirButtonBlue,
          ),
        );
        return;
      }

      showModalBottomSheet(
        context: context,
        backgroundColor: isDark ? ColorPalette.gray800 : Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (context) => Container(
          padding: const EdgeInsets.all(24),
          height: MediaQuery.of(context).size.height * 0.7,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'বাকির ইতিহাস',
                style: GoogleFonts.hindSiliguri(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: isDark ? ColorPalette.gray100 : ColorPalette.gray900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${NumberFormatter.formatIntToBengali(transactions.length)} টি সাম্প্রতিক লেনদেন',
                style: GoogleFonts.hindSiliguri(
                  fontSize: 13,
                  color: isDark ? ColorPalette.gray400 : ColorPalette.gray600,
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.builder(
                  itemCount: transactions.length,
                  itemBuilder: (context, index) {
                    final txn = transactions[index];
                    final customerId = txn['customer_id'] as String?;
                    final customerName =
                        txn['customer_name'] as String? ?? 'Unknown';
                    final phone = txn['customer_phone'] as String?;
                    final type = txn['transaction_type'] as String? ?? '';
                    final amount = (txn['amount'] as num?)?.toDouble() ?? 0.0;
                    final note = txn['note'] as String?;
                    final createdAtStr = txn['created_at'] as String?;
                    final createdAt = createdAtStr != null
                        ? DateTime.tryParse(createdAtStr)
                        : null;

                    final isReceive = type.toUpperCase() == 'RECEIVED';
                    final color = isReceive
                        ? ColorPalette.bakirGiveGreenText
                        : ColorPalette.bakirReceiveRedText;
                    final icon =
                        isReceive ? Icons.arrow_downward : Icons.arrow_upward;

                    return InkWell(
                      onTap: () async {
                        // Close bottom sheet
                        Navigator.pop(context);
                        // Get customer and navigate
                        if (customerId != null) {
                          final customer = await _customerService
                              .getCustomerById(customerId);
                          if (customer != null && mounted) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    DynamicDueDetailsScreen(customer: customer),
                              ),
                            );
                          }
                        }
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark ? ColorPalette.gray700 : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark
                                ? ColorPalette.gray600
                                : ColorPalette.gray200,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: color.withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(icon, color: color, size: 16),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    customerName,
                                    style: GoogleFonts.hindSiliguri(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                      color: isDark
                                          ? ColorPalette.gray100
                                          : ColorPalette.gray900,
                                    ),
                                  ),
                                  if (phone != null && phone.isNotEmpty)
                                    Text(
                                      phone,
                                      style: GoogleFonts.hindSiliguri(
                                        fontSize: 12,
                                        color: isDark
                                            ? ColorPalette.gray400
                                            : ColorPalette.gray600,
                                      ),
                                    ),
                                  if (note != null && note.isNotEmpty)
                                    Text(
                                      note,
                                      style: GoogleFonts.hindSiliguri(
                                        fontSize: 11,
                                        color: isDark
                                            ? ColorPalette.gray500
                                            : ColorPalette.gray500,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  NumberFormatter.formatCurrencyInt(amount),
                                  style: GoogleFonts.hindSiliguri(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: color,
                                  ),
                                ),
                                if (createdAt != null)
                                  Text(
                                    NumberFormatter.formatBanglaDate(createdAt),
                                    style: GoogleFonts.hindSiliguri(
                                      fontSize: 11,
                                      color: isDark
                                          ? ColorPalette.gray500
                                          : ColorPalette.gray500,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error loading history: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Export customer list to clipboard as text
  void _exportToClipboard() async {
    try {
      final snapshot = await _customersStream?.first;
      if (snapshot == null || snapshot.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No customers to export'),
            backgroundColor: ColorPalette.nileBlue,
          ),
        );
        return;
      }

      final filteredCustomers = _applyFilters(snapshot);
      final summary = _computeSummary(snapshot);

      final buffer = StringBuffer();
      buffer.writeln('=== CUSTOMER REPORT ===');
      buffer.writeln(
          'Generated: ${DateFormat('MMM dd, yyyy HH:mm').format(DateTime.now())}');
      buffer.writeln('');
      buffer.writeln('SUMMARY:');
      buffer.writeln(
          'To Receive: ৳ ${NumberFormat('#,##0').format(summary['toReceive'])}');
      buffer.writeln(
          'To Give: ৳ ${NumberFormat('#,##0').format(summary['toGive'])}');
      buffer.writeln(
          'Net Total: ৳ ${NumberFormat('#,##0').format(summary['netTotal'])}');
      buffer.writeln('');
      buffer.writeln('CUSTOMERS (${filteredCustomers.length}):');
      buffer.writeln('-' * 50);

      for (var customer in filteredCustomers) {
        buffer.writeln('Name: ${customer.name ?? 'N/A'}');
        if (customer.phone != null && customer.phone!.isNotEmpty) {
          buffer.writeln('Phone: ${customer.phone}');
        }
        buffer.writeln(
            'Due: ৳ ${NumberFormat('#,##0').format(customer.totalDue)}');
        if (customer.lastTransactionDate != null) {
          buffer.writeln(
              'Last Transaction: ${DateFormat('MMM dd, yyyy').format(customer.lastTransactionDate!)}');
        }
        buffer.writeln('-' * 50);
      }

      await Clipboard.setData(ClipboardData(text: buffer.toString()));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Report copied to clipboard'),
          backgroundColor: ColorPalette.tealAccent,
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error exporting: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}
