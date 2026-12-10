import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/expense_category.dart';
import 'package:wavezly/screens/category_creation_screen.dart';
import 'package:wavezly/screens/expense_entry_screen.dart';
import 'package:wavezly/screens/expense_list_screen.dart';
import 'package:wavezly/services/expense_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/widgets/hk/hk_icon.dart';

/// Illustrated tile icon for an expense category's stored Material icon name.
HkIcons expenseIconFor(String iconName) {
  switch (iconName) {
    case 'payments':
      return HkIcons.expenseSalary;
    case 'inventory_2':
      return HkIcons.expensePurchase;
    case 'receipt':
      return HkIcons.expenseBill;
    case 'storefront':
      return HkIcons.expenseRent;
    case 'local_shipping':
      return HkIcons.expenseTransport;
    default:
      return HkIcons.expenseDefault;
  }
}

/// Starter categories বেতন, কেনা, বিল, ভাড়া. They have no id: the first tap
/// saves one as a user category (see
/// [_ExpenseManagementScreenV3State._openDefault]).
List<ExpenseCategory> defaultExpenseCategories() => [
      ExpenseCategory(
        name: 'Salary',
        nameBengali: 'বেতন',
        iconName: 'payments',
        iconColor: 'emerald600',
        bgColor: 'emerald100',
      ),
      ExpenseCategory(
        name: 'Purchase',
        nameBengali: 'কেনা',
        iconName: 'inventory_2',
        iconColor: 'orange600',
        bgColor: 'orange100',
      ),
      ExpenseCategory(
        name: 'Bill',
        nameBengali: 'বিল',
        iconName: 'receipt',
        iconColor: 'blue600',
        bgColor: 'blue100',
      ),
      ExpenseCategory(
        name: 'Rent',
        nameBengali: 'ভাড়া',
        iconName: 'storefront',
        iconColor: 'purple600',
        bgColor: 'purple100',
      ),
    ];

/// The grid's categories: the saved ones, then each default whose name is
/// not saved yet, so tapping one default does not hide the others.
List<ExpenseCategory> withDefaultExpenseCategories(
  List<ExpenseCategory> saved,
) {
  final names = saved.map((c) => c.nameBengali).toSet();
  return [
    ...saved,
    ...defaultExpenseCategories().where((d) => !names.contains(d.nameBengali)),
  ];
}

/// খরচ: month summary, then a grid of expense categories. Tapping a
/// category opens the add form with that category chosen.
class ExpenseManagementScreenV3 extends StatefulWidget {
  const ExpenseManagementScreenV3({super.key});

  @override
  State<ExpenseManagementScreenV3> createState() =>
      _ExpenseManagementScreenV3State();
}

class _ExpenseManagementScreenV3State extends State<ExpenseManagementScreenV3> {
  final TextEditingController _searchController = TextEditingController();
  final ExpenseService _expenseService = ExpenseService();

  List<ExpenseCategory> _categories = [];
  double _currentMonthTotal = 0.0;
  double _previousMonthTotal = 0.0;
  bool _isLoading = true;
  bool _isRefreshing = false;
  bool _isCreatingDefault = false;
  int _requestId = 0;
  StreamSubscription<int>? _expenseChangesSubscription;
  StreamSubscription<int>? _categoryChangesSubscription;

  @override
  void initState() {
    super.initState();
    _loadData();
    _searchController.addListener(_onSearchChanged);
    _expenseChangesSubscription =
        _expenseService.watchExpenseChanges().listen((_) {
      if (mounted) {
        _loadData(isRefresh: true);
      }
    });
    _categoryChangesSubscription =
        _expenseService.watchCategoryChanges().listen((_) {
      if (mounted) {
        _loadData(isRefresh: true);
      }
    });
  }

  @override
  void dispose() {
    _expenseChangesSubscription?.cancel();
    _categoryChangesSubscription?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData({bool isRefresh = false}) async {
    // Increment request ID to track this specific load operation
    final currentRequestId = ++_requestId;

    if (mounted) {
      setState(() {
        if (_categories.isEmpty) {
          _isLoading = !isRefresh;
        } else {
          _isRefreshing = isRefresh;
        }
      });
    }

    try {
      final results = await Future.wait([
        _expenseService.getCategories(forceRefresh: isRefresh),
        _expenseService.getCurrentAndPreviousMonthTotals(
            forceRefresh: isRefresh,),
      ]);

      final categories = results[0] as List<ExpenseCategory>;
      final totals = results[1] as Map<String, double>;

      // Only apply response if this is still the latest request
      if (mounted && currentRequestId == _requestId) {
        setState(() {
          _categories = categories;
          _currentMonthTotal = totals['current'] ?? 0.0;
          _previousMonthTotal = totals['previous'] ?? 0.0;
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
        _showError(AppStrings.of(context).expenseLoadError('$e'));
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: ColorPalette.red500,
      ),
    );
  }

  void _onSearchChanged() => setState(() {});

  /// [withDefaultExpenseCategories], filtered by the search text.
  List<ExpenseCategory> get _visibleCategories {
    final source = withDefaultExpenseCategories(_categories);
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return source;
    return source.where((category) {
      return category.nameBengali.toLowerCase().contains(query) ||
          category.name.toLowerCase().contains(query) ||
          (category.descriptionBengali?.toLowerCase().contains(query) ??
              false);
    }).toList();
  }

  void _onTileTap(ExpenseCategory category) {
    if (category.id == null) {
      _openDefault(category);
    } else {
      _onCategoryTap(category);
    }
  }

  /// Saves a default category (unless one with the same name exists by now)
  /// so the expense is stored under its id, then opens the add form.
  Future<void> _openDefault(ExpenseCategory category) async {
    if (_isCreatingDefault) return;
    setState(() => _isCreatingDefault = true);
    try {
      final existing = await _expenseService.getCategories(forceRefresh: true);
      ExpenseCategory? saved;
      for (final c in existing) {
        if (c.nameBengali == category.nameBengali) {
          saved = c;
          break;
        }
      }
      saved ??= await _expenseService.createCategory(category);
      if (!mounted) return;
      _onCategoryTap(saved);
    } catch (e) {
      if (mounted) {
        _showError(AppStrings.of(context).expenseCategoryError('$e'));
      }
    } finally {
      if (mounted) setState(() => _isCreatingDefault = false);
    }
  }

  void _onCategoryTap(ExpenseCategory category) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ExpenseEntryScreen(preSelectedCategory: category),
      ),
    ).then((result) {
      if (result == true) {
        _loadData(isRefresh: true);
      }
    });
  }

  void _onExpenseListTap() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ExpenseListScreen()),
    ).then((result) {
      if (result == true) {
        _loadData(isRefresh: true);
      }
    });
  }

  void _onNewCategoryTap() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CategoryCreationScreen()),
    ).then((result) {
      if (result == true) {
        _loadData(isRefresh: true);
      }
    });
  }

  String _currentMonthName(AppStrings strings) {
    final now = DateTime.now();
    if (strings.isEnglish) return DateFormat('MMMM, yyyy', 'en').format(now);
    const banglaMonths = [
      'জানুয়ারি',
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
      'ডিসেম্বর',
    ];
    return '${banglaMonths[now.month - 1]}, '
        '${NumberFormatter.formatIntToBengali(now.year)}';
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      backgroundColor: ColorPalette.canvas,
      appBar: HkAppBar(
        title: strings.expenseTitle,
        actions: [
          HkIconButton(
            icon: Icons.help_outline,
            filled: true,
            tooltip: strings.hkHelp,
            onPressed: () {
              // TODO: Show help dialog
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => _loadData(isRefresh: true),
              child: _buildBody(strings),
            ),
    );
  }

  Widget _buildBody(AppStrings strings) {
    final visible = _visibleCategories;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(
        horizontal: HkSpace.screenMargin,
        vertical: 12,
      ),
      children: [
        Stack(
          children: [
            _SummaryCard(
              monthName: _currentMonthName(strings),
              currentTotal: _currentMonthTotal,
              previousTotal: _previousMonthTotal,
              onExpenseListTap: _onExpenseListTap,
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
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                strings.expenseNew,
                style: HkText.body.copyWith(fontSize: 16),
              ),
            ),
            SizedBox(
              width: 140,
              child: HkOutlinedButton(
                icon: Icons.add,
                label: strings.expenseAddCategory,
                onPressed: _onNewCategoryTap,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        HkSearchField(
          hint: strings.expenseSearchHint,
          controller: _searchController,
        ),
        const SizedBox(height: 16),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Text(
              strings.expenseNoMatch,
              textAlign: TextAlign.center,
              style: HkText.body.copyWith(color: AppTheme.textSecondary),
            ),
          )
        else
          ExpenseCategoryGrid(
            categories: visible,
            onTap: _isCreatingDefault ? null : _onTileTap,
          ),
        const SizedBox(height: 24),
      ],
    );
  }
}

/// 3-column grid of filled [HkTile]s: 40dp icon above the category name.
class ExpenseCategoryGrid extends StatelessWidget {
  const ExpenseCategoryGrid({
    super.key,
    required this.categories,
    required this.onTap,
  });

  final List<ExpenseCategory> categories;
  final ValueChanged<ExpenseCategory>? onTap;

  static const double tileHeight = 88;
  static const double iconSize = 40;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: HkSpace.gap,
        mainAxisSpacing: HkSpace.gap,
        mainAxisExtent: tileHeight,
      ),
      itemCount: categories.length,
      itemBuilder: (context, index) {
        final category = categories[index];
        return HkTile(
          style: HkTileStyle.filled,
          iconSize: iconSize,
          icon: HkIcon(expenseIconFor(category.iconName), size: iconSize),
          label: category.nameBengali,
          onTap: onTap == null ? null : () => onTap!(category),
        );
      },
    );
  }
}

// ============================================================================
// SUMMARY CARD WIDGET
// ============================================================================

class _SummaryCard extends StatelessWidget {
  final String monthName;
  final double currentTotal;
  final double previousTotal;
  final VoidCallback onExpenseListTap;

  const _SummaryCard({
    required this.monthName,
    required this.currentTotal,
    required this.previousTotal,
    required this.onExpenseListTap,
  });

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);

    double percentageChange = 0.0;
    bool isDecrease = false;
    if (previousTotal > 0) {
      percentageChange = ((currentTotal - previousTotal) / previousTotal) * 100;
      isDecrease = percentageChange < 0;
    }

    // No change (including both months at 0) is neutral, not a red increase.
    // With nothing spent last month a percentage cannot be computed.
    final bool isUnchanged = currentTotal == previousTotal;
    final bool isNewSpending = previousTotal <= 0 && currentTotal > 0;
    final Color comparisonColor = isUnchanged
        ? ColorPalette.surface
        : (isDecrease ? ColorPalette.green100 : ColorPalette.red100);
    final percent =
        NumberFormatter.formatIntToBengali(percentageChange.abs().round());
    final String comparisonText = isUnchanged
        ? strings.expenseNoChange
        : isNewSpending
            ? strings.expenseNoPrevious
            : (isDecrease
                ? strings.expenseLess(percent)
                : strings.expenseMore(percent));

    final onCard = HkText.body.copyWith(color: ColorPalette.surface);

    return Container(
      padding: const EdgeInsets.fromLTRB(
          HkSpace.cardPadding, HkSpace.cardPadding, HkSpace.cardPadding, 10,),
      decoration: BoxDecoration(
        color: ColorPalette.primary,
        borderRadius: BorderRadius.circular(HkRadius.card),
        boxShadow: ColorPalette.cardShadow,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.expenseTotal,
                      style: onCard.copyWith(color: ColorPalette.appBarStart),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatTaka(currentTotal),
                      style: onCard.copyWith(
                          fontSize: 20, fontWeight: FontWeight.w700,),
                    ),
                    const SizedBox(height: 2),
                    Text(monthName, style: onCard),
                  ],
                ),
              ),
              _ExpenseListButton(
                label: strings.expenseList,
                onTap: onExpenseListTap,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Divider(
            height: 1,
            thickness: 1,
            color: ColorPalette.surface.withValues(alpha: 0.25),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  strings.expenseLastMonth,
                  style: onCard.copyWith(
                    fontSize: 12,
                    color: ColorPalette.surface.withValues(alpha: 0.8),
                  ),
                ),
              ),
              if (!isUnchanged) ...[
                Icon(
                  isDecrease ? Icons.trending_down : Icons.trending_up,
                  color: comparisonColor,
                  size: 16,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                comparisonText,
                style: onCard.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: comparisonColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Round white ⇄ button with its label below; the whole column is the tap
/// target.
class _ExpenseListButton extends StatelessWidget {
  const _ExpenseListButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(HkRadius.card),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
                minWidth: HkSize.minTap, minHeight: HkSize.minTap,),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: ColorPalette.surface,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.swap_horiz,
                      color: ColorPalette.primary,
                      size: 26,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    style: HkText.body.copyWith(
                        fontSize: 16, color: ColorPalette.surface,),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
