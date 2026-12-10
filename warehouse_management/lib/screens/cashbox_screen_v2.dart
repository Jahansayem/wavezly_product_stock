import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/models/cashbox_summary.dart';
import 'package:wavezly/models/cashbox_transaction.dart';
import 'package:wavezly/services/cashbox_service.dart';
import 'package:wavezly/repositories/cashbox_repository.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/screens/cashbox_entry_screen.dart';
import 'package:wavezly/widgets/hk/hk.dart';

/// Cashbox Screen V2 - Matching Google Stitch Design
/// Primary color: #00897B (Teal), Material 3 design with Hind Siliguri font
/// Tracks cash flow: both incoming (cash in) and outgoing (cash out) transactions
class CashboxScreenV2 extends StatefulWidget {
  const CashboxScreenV2({Key? key}) : super(key: key);

  @override
  State<CashboxScreenV2> createState() => _CashboxScreenV2State();
}

class _CashboxScreenV2State extends State<CashboxScreenV2> {
  final CashboxService _cashboxService = CashboxService();
  final CashboxRepository _cashboxRepository = CashboxRepository();

  HkPeriod _selectedRange = HkPeriod.year;
  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now();
  CashboxSummary? _summary;
  List<CashboxTransaction> _transactions = [];
  bool _isLoading = true;
  bool _isRefreshing = false;
  int _requestId = 0;
  StreamSubscription<int>? _transactionChangesSubscription;

  @override
  void initState() {
    super.initState();
    _initializeDateRange();
    _loadData();
    _transactionChangesSubscription =
        _cashboxService.watchTransactionChanges().listen((_) {
      if (mounted) {
        _loadData(isRefresh: true);
      }
    });
    // Trigger initial sync
    _cashboxRepository.triggerCashboxSyncIfNeeded();
  }

  @override
  void dispose() {
    _transactionChangesSubscription?.cancel();
    super.dispose();
  }

  void _initializeDateRange() {
    final now = DateTime.now();
    switch (_selectedRange) {
      case HkPeriod.day:
        _startDate = DateTime(now.year, now.month, now.day);
        _endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
        break;
      case HkPeriod.month:
        _startDate = DateTime(now.year, now.month, 1);
        _endDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
        break;
      case HkPeriod.year:
        _startDate = DateTime(now.year, 1, 1);
        _endDate = DateTime(now.year, 12, 31, 23, 59, 59);
        break;
      case HkPeriod.allTime:
        _startDate = DateTime(2000, 1, 1);
        _endDate = now;
        break;
      case HkPeriod.custom:
        // Keep current dates
        break;
    }
  }

  Future<void> _loadData({bool isRefresh = false}) async {
    // Increment request ID to track this specific load operation
    final currentRequestId = ++_requestId;

    // Set appropriate loading flag
    if (mounted) {
      setState(() {
        if (_summary == null) {
          _isLoading = true;
        } else {
          _isRefreshing = isRefresh;
        }
      });
    }

    try {
      // Single fetch for transactions
      final transactions = await _cashboxService.getTransactions(
        startDate: _startDate,
        endDate: _endDate,
      );

      // Build summary from fetched transactions (no duplicate query)
      final summary = _cashboxService.buildSummaryFromTransactions(
        transactions,
        _startDate,
        _endDate,
      );

      // Only apply response if this is still the latest request
      if (mounted && currentRequestId == _requestId) {
        setState(() {
          _summary = summary;
          _transactions = transactions;
          _isLoading = false;
          _isRefreshing = false;
        });
      }
    } catch (e) {
      // Only show error if this is still the latest request
      if (mounted && currentRequestId == _requestId) {
        setState(() {
          _isLoading = false;
          _isRefreshing = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'ডেটা লোড করতে সমস্যা হয়েছে: $e',
              style: GoogleFonts.anekBangla(),
            ),
            backgroundColor: ColorPalette.red500,
          ),
        );
      }
    }
  }

  void _onRangeChanged(HkPeriod newRange) {
    setState(() {
      _selectedRange = newRange;
      _initializeDateRange();
    });
    _loadData(isRefresh: true);
  }

  void _onChevronLeft() {
    setState(() {
      switch (_selectedRange) {
        case HkPeriod.day:
          _startDate = _startDate.subtract(const Duration(days: 1));
          _endDate = _endDate.subtract(const Duration(days: 1));
          break;
        case HkPeriod.month:
          _startDate = DateTime(_startDate.year, _startDate.month - 1, 1);
          _endDate =
              DateTime(_startDate.year, _startDate.month + 1, 0, 23, 59, 59);
          break;
        case HkPeriod.year:
          _startDate = DateTime(_startDate.year - 1, 1, 1);
          _endDate = DateTime(_startDate.year, 12, 31, 23, 59, 59);
          break;
        default:
          break;
      }
    });
    _loadData(isRefresh: true);
  }

  void _onChevronRight() {
    setState(() {
      switch (_selectedRange) {
        case HkPeriod.day:
          _startDate = _startDate.add(const Duration(days: 1));
          _endDate = _endDate.add(const Duration(days: 1));
          break;
        case HkPeriod.month:
          _startDate = DateTime(_startDate.year, _startDate.month + 1, 1);
          // _startDate is already the new month: its last day is month+1, day 0
          _endDate =
              DateTime(_startDate.year, _startDate.month + 1, 0, 23, 59, 59);
          break;
        case HkPeriod.year:
          _startDate = DateTime(_startDate.year + 1, 1, 1);
          _endDate = DateTime(_startDate.year, 12, 31, 23, 59, 59);
          break;
        default:
          break;
      }
    });
    _loadData(isRefresh: true);
  }

  void _onCashInTap() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            CashboxEntryScreen(transactionType: TransactionType.cashIn),
      ),
    ).then((_) {
      _cashboxRepository.triggerCashboxSyncIfNeeded();
      _loadData(isRefresh: true);
    });
  }

  void _onCashOutTap() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            CashboxEntryScreen(transactionType: TransactionType.cashOut),
      ),
    ).then((_) {
      _cashboxRepository.triggerCashboxSyncIfNeeded();
      _loadData(isRefresh: true);
    });
  }

  void _onFilterTap() {
    // TODO: Implement filter dialog
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'ফিল্টার শীঘ্রই আসছে',
          style: GoogleFonts.anekBangla(),
        ),
      ),
    );
  }

  String _formatBengaliNumber(double number) {
    final bengaliDigits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
    final intValue = number.abs().round();
    final formatted = intValue.toString().split('').map((d) {
      final digit = int.tryParse(d);
      return digit != null ? bengaliDigits[digit] : d;
    }).join('');
    return number < 0 ? '-$formatted' : formatted;
  }

  String _getDateRangeText() {
    final banglaMonths = [
      'জানুয়ারী',
      'ফেব্রুয়ারি',
      'মার্চ',
      'এপ্রিল',
      'মে',
      'জুন',
      'জুলাই',
      'আগস্ট',
      'সেপ্টেম্বর',
      'অক্টোবর',
      'নভেম্বর',
      'ডিসেম্বর'
    ];

    switch (_selectedRange) {
      case HkPeriod.day:
        return '${_formatBengaliNumber(_startDate.day.toDouble())} ${banglaMonths[_startDate.month - 1]}';
      case HkPeriod.month:
        return '${banglaMonths[_startDate.month - 1]} ${_formatBengaliNumber(_startDate.year.toDouble())}';
      case HkPeriod.year:
        final startDay = _formatBengaliNumber(1);
        final endDay = _formatBengaliNumber(31);
        return '$startDay ${banglaMonths[0]} - $endDay ${banglaMonths[11]} ${_formatBengaliNumber(_startDate.year.toDouble())}';
      case HkPeriod.allTime:
        return 'সব সময়';
      case HkPeriod.custom:
        return 'কাস্টম';
    }
  }

  String _getPeriodBadgeText() {
    switch (_selectedRange) {
      case HkPeriod.day:
        return 'বর্তমান দিন';
      case HkPeriod.month:
        return 'বর্তমান মাস';
      case HkPeriod.year:
        return 'বর্তমান বছর';
      case HkPeriod.allTime:
        return 'সব সময়';
      case HkPeriod.custom:
        return 'কাস্টম';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorPalette.canvas,
      appBar: HkAppBar(
        title: 'ক্যাশবক্স',
        actions: [
          HkIconButton(
            icon: Icons.help_outline,
            tooltip: AppStrings.maybeOf(context).hkHelp,
            filled: true,
            onPressed: () {
              // TODO: Show help dialog
            },
          ),
        ],
      ),
      bottomNavigationBar: HkBottomActionBar(
        children: [
          HkPrimaryButton(
            label: 'ক্যাশ ইন',
            icon: Icons.add_circle_outline,
            variant: HkButtonVariant.success,
            onPressed: _onCashInTap,
          ),
          HkPrimaryButton(
            label: 'ক্যাশ আউট',
            icon: Icons.remove_circle_outline,
            variant: HkButtonVariant.danger,
            onPressed: _onCashOutTap,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await _cashboxRepository.triggerCashboxSyncIfNeeded(force: true);
          await _loadData(isRefresh: true);
        },
        child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(HkSpace.screenMargin,
                    HkSpace.screenMargin, HkSpace.screenMargin, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Balance summary
                    Stack(
                      children: [
                        HkDateRangeBar(
                          dateRangeText: _getDateRangeText(),
                          label: 'ব্যালেন্স',
                          amount: formatTaka(_summary?.balance ?? 0.0),
                          badge: HkBadgePill(_getPeriodBadgeText()),
                          isLoading: _isLoading,
                          onPrevious: _canStep ? _onChevronLeft : null,
                          onNext: _canStep ? _onChevronRight : null,
                        ),
                        if (_isRefreshing)
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.7),
                                borderRadius:
                                    BorderRadius.circular(HkRadius.card),
                              ),
                              child: const Center(
                                child: SizedBox(
                                  width: 24,
                                  height: 24,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),

                    // Period chips; their 48dp tap height spaces them.
                    HkPeriodChips(
                      selected: _selectedRange,
                      onChanged: _onRangeChanged,
                    ),
                    const SizedBox(height: 4),

                    // Cash In / Cash Out Summary Cards
                    Row(
                      children: [
                        Expanded(
                          child: _SummaryCard(
                            title: 'ক্যাশ ইন',
                            amount: _summary?.totalCashIn ?? 0.0,
                            icon: Icons.arrow_downward,
                            borderColor: ColorPalette.green500,
                            iconBgColor: const Color(0xFFF0FDF4), // green-50
                            iconColor: ColorPalette.green500,
                            amountColor: ColorPalette.green500,
                            isLoading: _isLoading,
                            formatNumber: _formatBengaliNumber,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _SummaryCard(
                            title: 'ক্যাশ আউট',
                            amount: _summary?.totalCashOut ?? 0.0,
                            icon: Icons.arrow_upward,
                            borderColor: ColorPalette.red500,
                            iconBgColor: const Color(0xFFFEF2F2), // red-50
                            iconColor: ColorPalette.red500,
                            amountColor: ColorPalette.red500,
                            isLoading: _isLoading,
                            formatNumber: _formatBengaliNumber,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Transaction Header
                    _TransactionHeader(
                      transactionCount: _summary?.transactionCount ?? 0,
                      formatNumber: _formatBengaliNumber,
                      onFilterTap: _onFilterTap,
                    ),
                    const SizedBox(height: 16),

                    // Transaction List or Empty State
                    if (_transactions.isEmpty && !_isLoading)
                      const _EmptyState()
                    else if (_transactions.isNotEmpty)
                      // Same list the totals above are built from
                      Column(
                        children: [
                          for (final transaction in _transactions)
                            _TransactionTile(
                              transaction: transaction,
                              formatNumber: _formatBengaliNumber,
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),

      ),
    );
  }

  /// ‹ › step day, month or year; all-time and custom have nothing to step.
  bool get _canStep =>
      _selectedRange == HkPeriod.day ||
      _selectedRange == HkPeriod.month ||
      _selectedRange == HkPeriod.year;
}

// ============================================================================
// SUMMARY CARD WIDGET (for Cash In / Cash Out)
// ============================================================================

class _SummaryCard extends StatelessWidget {
  final String title;
  final double amount;
  final IconData icon;
  final Color borderColor;
  final Color iconBgColor;
  final Color iconColor;
  final Color amountColor;
  final bool isLoading;
  final String Function(double) formatNumber;

  const _SummaryCard({
    required this.title,
    required this.amount,
    required this.icon,
    required this.borderColor,
    required this.iconBgColor,
    required this.iconColor,
    required this.amountColor,
    required this.isLoading,
    required this.formatNumber,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: const Border(
          left: BorderSide(width: 4, color: Colors.transparent),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            offset: const Offset(0, 2),
            blurRadius: 4,
          ),
        ],
      ),
      child: Stack(
        children: [
          // Left border accent
          Positioned(
            left: -16,
            top: -16,
            bottom: -16,
            child: Container(
              width: 4,
              decoration: BoxDecoration(
                color: borderColor,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(12),
                  bottomLeft: Radius.circular(12),
                ),
              ),
            ),
          ),

          // Content
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title + Icon
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.anekBangla(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: ColorPalette.gray500,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: iconBgColor,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      size: 14,
                      color: iconColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Amount
              Text(
                isLoading ? '...' : formatTaka(amount),
                style: GoogleFonts.anekBangla(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: amountColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TRANSACTION HEADER WIDGET
// ============================================================================

class _TransactionHeader extends StatelessWidget {
  final int transactionCount;
  final String Function(double) formatNumber;
  final VoidCallback onFilterTap;

  const _TransactionHeader({
    required this.transactionCount,
    required this.formatNumber,
    required this.onFilterTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'মোট লেনদেন: ${formatNumber(transactionCount.toDouble())}',
          style: GoogleFonts.anekBangla(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: ColorPalette.gray800,
          ),
        ),
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            onTap: onFilterTap,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                border: Border.all(color: ColorPalette.gray200),
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    offset: const Offset(0, 1),
                    blurRadius: 2,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.filter_list,
                    size: 18,
                    color: ColorPalette.gray600,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'ফিল্টার',
                    style: GoogleFonts.anekBangla(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: ColorPalette.gray600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// EMPTY STATE WIDGET
// ============================================================================

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.6,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: ColorPalette.gray100,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.receipt_long,
                size: 64,
                color: ColorPalette.gray400,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'কোন লেনদেন পাওয়া যায়নি',
              style: GoogleFonts.anekBangla(
                fontSize: 14,
                color: ColorPalette.gray500,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'লেনদেন শুরু করতে নিচে বাটন চাপুন',
              style: GoogleFonts.anekBangla(
                fontSize: 12,
                color: ColorPalette.gray400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// TRANSACTION TILE WIDGET
// ============================================================================

class _TransactionTile extends StatelessWidget {
  final CashboxTransaction transaction;
  final String Function(double) formatNumber;

  const _TransactionTile({
    required this.transaction,
    required this.formatNumber,
  });

  static const _banglaMonths = [
    'জানুয়ারী',
    'ফেব্রুয়ারি',
    'মার্চ',
    'এপ্রিল',
    'মে',
    'জুন',
    'জুলাই',
    'আগস্ট',
    'সেপ্টেম্বর',
    'অক্টোবর',
    'নভেম্বর',
    'ডিসেম্বর'
  ];

  @override
  Widget build(BuildContext context) {
    final isCashIn = transaction.transactionType == TransactionType.cashIn;
    final color = isCashIn ? ColorPalette.green500 : ColorPalette.red500;
    final date = transaction.transactionDate;
    final dateText = '${formatNumber(date.day.toDouble())} '
        '${_banglaMonths[date.month - 1]} '
        '${formatNumber(date.year.toDouble())}';
    final description = transaction.description.trim();
    final category = transaction.category?.trim() ?? '';
    final title = description.isNotEmpty
        ? description
        : (isCashIn ? 'ক্যাশ ইন' : 'ক্যাশ আউট');

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColorPalette.gray100),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isCashIn ? Icons.south_west : Icons.north_east,
              size: 18,
              color: color,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.anekBangla(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  category.isNotEmpty ? '$dateText • $category' : dateText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.anekBangla(
                    fontSize: 12,
                    color: ColorPalette.gray500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${isCashIn ? '+' : '-'}${formatTaka(transaction.amount)}',
            style: GoogleFonts.anekBangla(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
