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
import 'package:wavezly/utils/date_formatter.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/screens/cashbox_entry_screen.dart';
import 'package:wavezly/widgets/hk/hk.dart';

/// ক্যাশবক্স: balance for a period (blue [HkDateRangeBar] + [HkPeriodChips]),
/// tinted cash-in / cash-out totals, the transaction list, and sticky
/// cash-in / cash-out buttons.
class CashboxScreenV2 extends StatefulWidget {
  const CashboxScreenV2({Key? key}) : super(key: key);

  @override
  State<CashboxScreenV2> createState() => _CashboxScreenV2State();
}

class _CashboxScreenV2State extends State<CashboxScreenV2> {
  final CashboxService _cashboxService = CashboxService();
  final CashboxRepository _cashboxRepository = CashboxRepository();

  HkPeriod _selectedRange = HkPeriod.year;

  // null bounds = all-time
  DateTime? _startDate;
  DateTime? _endDate;
  CashboxSummary? _summary;
  List<CashboxTransaction> _transactions = [];
  bool _isLoading = true;
  bool _isRefreshing = false;
  int _requestId = 0;
  StreamSubscription<int>? _transactionChangesSubscription;

  @override
  void initState() {
    super.initState();
    _setRange(HkPeriodRange.current(_selectedRange, DateTime.now()));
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

  void _setRange(({DateTime? start, DateTime? end}) r) {
    _startDate = r.start;
    _endDate = r.end;
  }

  Future<void> _loadData({bool isRefresh = false}) async {
    // Increment request ID to track this specific load operation
    final currentRequestId = ++_requestId;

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
      // Null bounds fetch every transaction (all-time).
      final transactions = await _cashboxService.getTransactions(
        startDate: _startDate,
        endDate: _endDate,
      );

      // Build summary from fetched transactions (no duplicate query).
      // All-time: the summary's dates span the fetched transactions.
      final now = DateTime.now();
      final dates = transactions.map((t) => t.transactionDate);
      final summary = _cashboxService.buildSummaryFromTransactions(
        transactions,
        _startDate ??
            (dates.isEmpty
                ? now
                : dates.reduce((a, b) => a.isBefore(b) ? a : b)),
        _endDate ?? now,
      );

      if (mounted && currentRequestId == _requestId) {
        setState(() {
          _summary = summary;
          _transactions = transactions;
          _isLoading = false;
          _isRefreshing = false;
        });
      }
    } catch (e) {
      if (mounted && currentRequestId == _requestId) {
        setState(() {
          _isLoading = false;
          _isRefreshing = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'ডেটা লোড করতে সমস্যা হয়েছে: $e',
              style: GoogleFonts.notoSansBengali(),
            ),
            backgroundColor: ColorPalette.danger,
          ),
        );
      }
    }
  }

  Future<void> _onRangeChanged(HkPeriod newRange) async {
    if (newRange == HkPeriod.custom) {
      final now = DateTime.now();
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: now.add(const Duration(days: 365)),
        initialDateRange: DateTimeRange(
          start: _startDate ?? DateTime(now.year, 1, 1),
          end: _endDate ?? now,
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
        _selectedRange = HkPeriod.custom;
        _startDate = picked.start;
        _endDate = DateTime(
          picked.end.year,
          picked.end.month,
          picked.end.day,
          23,
          59,
          59,
        );
      });
    } else {
      setState(() {
        _selectedRange = newRange;
        _setRange(HkPeriodRange.current(newRange, DateTime.now()));
      });
    }
    _loadData(isRefresh: true);
  }

  void _step(int direction) {
    final start = _startDate;
    if (!HkPeriodRange.canStep(_selectedRange) || start == null) return;
    setState(() {
      _setRange(HkPeriodRange.step(_selectedRange, start, direction));
    });
    _loadData(isRefresh: true);
  }

  void _openEntry(TransactionType type) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CashboxEntryScreen(transactionType: type),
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
          AppStrings.of(context).filterComingSoon,
          style: GoogleFonts.notoSansBengali(),
        ),
      ),
    );
  }

  void _showHelp() {
    final strings = AppStrings.of(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(strings.hkHelp, style: HkText.title),
        content: Text(strings.cashboxHelpBody, style: HkText.body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(strings.helpGotIt),
          ),
        ],
      ),
    );
  }

  String _getDateRangeText(AppStrings strings) {
    final start = _startDate;
    final end = _endDate;
    if (start == null || end == null) return strings.periodAllTime;
    return DateFormatter.ledgerRange(start, end);
  }

  /// "বর্তমান দিন/মাস/বছর" while the range is the current one; null once
  /// ‹ › leave it, and for all-time / custom.
  String? _badgeText(AppStrings strings) {
    if (!HkPeriodRange.contains(_startDate, _endDate, DateTime.now())) {
      return null;
    }
    return switch (_selectedRange) {
      HkPeriod.day => strings.cashboxCurrentDay,
      HkPeriod.month => strings.cashboxCurrentMonth,
      HkPeriod.year => strings.cashboxCurrentYear,
      HkPeriod.allTime || HkPeriod.custom => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final badge = _badgeText(strings);
    final canStep = HkPeriodRange.canStep(_selectedRange);
    return Scaffold(
      appBar: HkAppBar(
        title: strings.cashboxTitle,
        actions: [
          HkIconButton(
            icon: Icons.help_outline,
            tooltip: strings.hkHelp,
            filled: true,
            onPressed: _showHelp,
          ),
        ],
      ),
      bottomNavigationBar: HkBottomActionBar(
        children: [
          HkPrimaryButton(
            label: strings.cashIn,
            icon: Icons.add_circle_outline,
            variant: HkButtonVariant.success,
            onPressed: () => _openEntry(TransactionType.cashIn),
          ),
          HkPrimaryButton(
            label: strings.cashOut,
            icon: Icons.remove_circle_outline,
            variant: HkButtonVariant.danger,
            onPressed: () => _openEntry(TransactionType.cashOut),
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
          padding: const EdgeInsets.fromLTRB(
            HkSpace.screenMargin,
            HkSpace.screenMargin,
            HkSpace.screenMargin,
            16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Balance summary
              Stack(
                children: [
                  HkDateRangeBar(
                    dateRangeText: _getDateRangeText(strings),
                    label: strings.cashboxBalance,
                    amount: formatTaka(_summary?.balance ?? 0.0),
                    badge: badge == null ? null : HkBadgePill(badge),
                    isLoading: _isLoading,
                    onPrevious: canStep ? () => _step(-1) : null,
                    onNext: canStep ? () => _step(1) : null,
                  ),
                  if (_isRefreshing)
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: ColorPalette.surface.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(HkRadius.card),
                        ),
                        child: const Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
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

              // Cash in / cash out totals
              Row(
                children: [
                  Expanded(
                    child: _CashTotalBox(
                      label: strings.cashIn,
                      amount: _summary?.totalCashIn ?? 0.0,
                      color: ColorPalette.success,
                      isLoading: _isLoading,
                    ),
                  ),
                  const SizedBox(width: HkSpace.gap * 2),
                  Expanded(
                    child: _CashTotalBox(
                      label: strings.cashOut,
                      amount: _summary?.totalCashOut ?? 0.0,
                      color: ColorPalette.danger,
                      isLoading: _isLoading,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: HkSpace.gap),

              _TransactionHeader(
                countText: strings.cashboxTotalTxns(
                  NumberFormatter.formatIntToBengali(
                    _summary?.transactionCount ?? 0,
                  ),
                ),
                filterLabel: strings.hkFilter,
                onFilterTap: _onFilterTap,
              ),
              const SizedBox(height: HkSpace.gap),

              if (_transactions.isEmpty && !_isLoading)
                Center(
                  child: HkEmptyState(
                    message: strings.noTransactionsYet,
                    screenKey: 'cashbox',
                  ),
                )
              else
                // Same list the totals above are built from
                for (final transaction in _transactions)
                  _TransactionTile(transaction: transaction),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// CASH IN / CASH OUT TOTAL BOX
// ============================================================================

/// Tinted box with the label above the amount, both centred.
class _CashTotalBox extends StatelessWidget {
  const _CashTotalBox({
    required this.label,
    required this.amount,
    required this.color,
    required this.isLoading,
  });

  final String label;
  final double amount;
  final Color color;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(HkRadius.card),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Column(
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: HkText.body.copyWith(color: color),
          ),
          const SizedBox(height: 2),
          Text(
            isLoading ? '…' : formatTaka(amount),
            textAlign: TextAlign.center,
            style: HkText.stat.copyWith(color: color),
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
  const _TransactionHeader({
    required this.countText,
    required this.filterLabel,
    required this.onFilterTap,
  });

  final String countText;
  final String filterLabel;
  final VoidCallback onFilterTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(countText, style: HkText.stat)),
        // Drawn 36dp tall inside a 48dp tap area.
        Semantics(
          button: true,
          label: filterLabel,
          excludeSemantics: true,
          child: InkWell(
            onTap: onFilterTap,
            borderRadius: BorderRadius.circular(HkRadius.button),
            child: SizedBox(
              height: HkSize.minTap,
              child: Center(
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: ColorPalette.surface,
                    border: Border.all(color: ColorPalette.gray400),
                    borderRadius: BorderRadius.circular(HkRadius.button),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.filter_alt_outlined,
                        size: 18,
                        color: AppTheme.textPrimary,
                      ),
                      const SizedBox(width: 4),
                      Text(filterLabel, style: HkText.body),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// TRANSACTION TILE WIDGET
// ============================================================================

class _TransactionTile extends StatelessWidget {
  final CashboxTransaction transaction;

  const _TransactionTile({required this.transaction});

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final isCashIn = transaction.transactionType == TransactionType.cashIn;
    final color = isCashIn ? ColorPalette.success : ColorPalette.danger;
    final dateText =
        '${DateFormatter.toBengaliDate(transaction.transactionDate)} '
        '${DateFormatter.getBengaliYear(transaction.transactionDate.year)}';
    final description = transaction.description.trim();
    final category = transaction.category?.trim() ?? '';
    final title = description.isNotEmpty
        ? description
        : (isCashIn ? strings.cashIn : strings.cashOut);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: ColorPalette.surface,
        borderRadius: BorderRadius.circular(HkRadius.card),
        boxShadow: ColorPalette.cardShadow,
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
                  style: GoogleFonts.notoSansBengali(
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
                  style: GoogleFonts.notoSansBengali(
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
            style: GoogleFonts.notoSansBengali(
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
