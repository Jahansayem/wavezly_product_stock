import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/product.dart';
import 'package:wavezly/models/stock_movement.dart';
import 'package:wavezly/services/product_service.dart';
import 'package:wavezly/services/stock_movement_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';

enum _Period { day, month, year, all, custom }

/// P1-5: every stock movement (sales, purchases, returns, manual updates),
/// newest first, with a date-range filter and a product picker.
/// Reads the local `stock_movements` ledger (offline-first).
///
/// Pass [productId] (and [productName] for the label) to open it filtered to
/// one product, e.g. from the product details screen.
class StockHistoryScreen extends StatefulWidget {
  const StockHistoryScreen({super.key, this.productId, this.productName});

  final String? productId;
  final String? productName;

  @override
  State<StockHistoryScreen> createState() => _StockHistoryScreenState();
}

class _StockHistoryScreenState extends State<StockHistoryScreen> {
  final StockMovementService _service = StockMovementService();

  StreamSubscription<int>? _changesSub;

  _Period _period = _Period.month;
  DateTime _anchor = DateTime.now();
  DateTimeRange? _customRange;
  String? _productId;
  String? _productName;

  List<StockMovement> _movements = const [];
  bool _loading = true;
  Object? _error;
  int _loadToken = 0;

  @override
  void initState() {
    super.initState();
    _productId = widget.productId;
    _productName = widget.productName;
    // A single product's history is short: show all of it by default.
    if (_productId != null) _period = _Period.all;
    _changesSub = _service.watchChanges().listen((_) => _load());
    _load();
  }

  @override
  void dispose() {
    _changesSub?.cancel();
    super.dispose();
  }

  // ---------------------------------------------------------------- data

  /// [start, end) of the selected period, or null for all time.
  DateTimeRange? get _range {
    final a = _anchor;
    switch (_period) {
      case _Period.day:
        final start = DateTime(a.year, a.month, a.day);
        return DateTimeRange(start: start, end: DateTime(a.year, a.month, a.day + 1));
      case _Period.month:
        return DateTimeRange(
          start: DateTime(a.year, a.month),
          end: DateTime(a.year, a.month + 1),
        );
      case _Period.year:
        return DateTimeRange(start: DateTime(a.year), end: DateTime(a.year + 1));
      case _Period.all:
        return null;
      case _Period.custom:
        final r = _customRange;
        if (r == null) return null;
        return DateTimeRange(
          start: DateTime(r.start.year, r.start.month, r.start.day),
          end: DateTime(r.end.year, r.end.month, r.end.day + 1),
        );
    }
  }

  Future<void> _load() async {
    final token = ++_loadToken;
    setState(() {
      _loading = _movements.isEmpty;
      _error = null;
    });
    try {
      final range = _range;
      final rows = await _service.getMovements(
        from: range?.start,
        to: range?.end,
        productId: _productId,
      );
      if (!mounted || token != _loadToken) return;
      setState(() {
        _movements = rows;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || token != _loadToken) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _setProduct(String? id, String? name) {
    if (id == _productId) return;
    setState(() {
      _productId = id;
      _productName = id == null ? null : name;
      _movements = const [];
    });
    _load();
  }

  Future<void> _pickProduct(AppStrings s) async {
    final picked = await showModalBottomSheet<_ProductChoice>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ColorPalette.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _ProductPickerSheet(
        strings: s,
        selectedId: _productId,
      ),
    );
    if (picked == null || !mounted) return;
    _setProduct(picked.id, picked.name);
  }

  void _setPeriod(_Period period) {
    if (period == _Period.custom) {
      _pickCustomRange();
      return;
    }
    setState(() {
      _period = period;
      _anchor = DateTime.now();
    });
    _load();
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: _customRange,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _period = _Period.custom;
      _customRange = picked;
    });
    _load();
  }

  void _step(int direction) {
    final a = _anchor;
    setState(() {
      switch (_period) {
        case _Period.day:
          _anchor = DateTime(a.year, a.month, a.day + direction);
          break;
        case _Period.month:
          _anchor = DateTime(a.year, a.month + direction);
          break;
        case _Period.year:
          _anchor = DateTime(a.year + direction);
          break;
        case _Period.all:
        case _Period.custom:
          break;
      }
    });
    _load();
  }

  bool get _canStep => _period == _Period.day ||
      _period == _Period.month ||
      _period == _Period.year;

  bool get _canStepForward {
    final range = _range;
    return _canStep && range != null && range.end.isBefore(DateTime.now());
  }

  // ---------------------------------------------------------- formatting

  String _localeCode(AppStrings s) => s.isEnglish ? 'en' : 'bn';

  String _num(AppStrings s, int n) =>
      s.isEnglish ? '$n' : NumberFormatter.formatIntToBengali(n);

  String _rangeLabel(AppStrings s) {
    final range = _range;
    if (range == null) return s.periodAllTime;
    final loc = _localeCode(s);
    final last = range.end.subtract(const Duration(days: 1));
    switch (_period) {
      case _Period.day:
        return DateFormat('d MMMM, y', loc).format(range.start);
      case _Period.year:
        return DateFormat('y', loc).format(range.start);
      case _Period.month:
      case _Period.custom:
      case _Period.all:
        final f = DateFormat('dd MMMM, yy', loc);
        return '${f.format(range.start)} - ${f.format(last)}';
    }
  }

  String _dayHeader(AppStrings s, DateTime day) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (day == today) return s.today;
    if (day == today.subtract(const Duration(days: 1))) return s.yesterday;
    final pattern = day.year == now.year ? 'dd MMMM' : 'dd MMMM, y';
    return DateFormat(pattern, _localeCode(s)).format(day);
  }

  String _time(AppStrings s, DateTime t) {
    if (s.isEnglish) return DateFormat.jm('en').format(t);
    final h = t.hour;
    final part = h < 12 && h >= 5
        ? s.timeMorning
        : h >= 12 && h < 15
            ? s.timeNoon
            : h >= 15 && h < 18
                ? s.timeAfternoon
                : h >= 18 && h < 20
                    ? s.timeEvening
                    : s.timeNight;
    final clock = DateFormat('hh:mm', 'en').format(t);
    return '$part ${NumberFormatter.englishToBengali(clock)}';
  }

  String _typeLabel(AppStrings s, String type) {
    switch (type) {
      case StockMovementType.sale:
        return s.stockMovementSale;
      case StockMovementType.purchase:
        return s.stockMovementPurchase;
      case StockMovementType.saleReturn:
        return s.stockMovementReturn;
      case StockMovementType.opening:
        return s.stockMovementOpening;
      case StockMovementType.recycleBin:
        return s.recycleBin;
      default:
        return s.stockMovementAdjustment;
    }
  }

  // --------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Theme(
      data: Theme.of(context).copyWith(
        textTheme: GoogleFonts.anekBanglaTextTheme(Theme.of(context).textTheme),
      ),
      child: Scaffold(
        backgroundColor: ColorPalette.gray100,
        body: Column(
          children: [
            _buildAppBar(s),
            _buildFilters(s),
            Expanded(child: _buildBody(s)),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar(AppStrings s) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [ColorPalette.offerYellowStart, ColorPalette.offerYellowEnd],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: EdgeInsets.only(
        top: MediaQuery.paddingOf(context).top + 8,
        left: 8,
        right: 16,
        bottom: 12,
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back, color: Colors.black87),
          ),
          Expanded(
            child: Text(
              s.stockHistoryTitle,
              style: GoogleFonts.anekBangla(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters(AppStrings s) {
    final periods = <(_Period, String)>[
      (_Period.day, s.periodDay),
      (_Period.month, s.periodMonth),
      (_Period.year, s.periodYear),
      (_Period.all, s.periodAllTime),
      (_Period.custom, s.periodCustom),
    ];

    return Container(
      color: ColorPalette.white,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(
        children: [
          // Range label with prev / next
          Row(
            children: [
              IconButton(
                onPressed: _canStep ? () => _step(-1) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  _rangeLabel(s),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.anekBangla(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: ColorPalette.slate900,
                  ),
                ),
              ),
              IconButton(
                onPressed: _canStepForward ? () => _step(1) : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          // Period chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (period, label) in periods)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: period == _Period.custom
                          ? Icon(
                              Icons.calendar_month,
                              size: 16,
                              color: _period == period
                                  ? Colors.white
                                  : ColorPalette.slate600,
                            )
                          : null,
                      label: Text(label),
                      selected: _period == period,
                      onSelected: (_) => _setPeriod(period),
                      showCheckmark: false,
                      selectedColor: ColorPalette.tealAccent,
                      backgroundColor: ColorPalette.white,
                      side: BorderSide(
                        color: _period == period
                            ? ColorPalette.tealAccent
                            : ColorPalette.slate200,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(100),
                      ),
                      labelStyle: GoogleFonts.anekBangla(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _period == period
                            ? Colors.white
                            : ColorPalette.slate900,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Product picker
          Material(
            color: ColorPalette.white,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _pickProduct(s),
              child: Container(
                height: 44,
                padding: const EdgeInsets.only(left: 12, right: 4),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: _productId == null
                        ? ColorPalette.slate200
                        : ColorPalette.tealAccent,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.inventory_2_outlined,
                      color: ColorPalette.slate600,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _productName ?? s.allProducts,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.anekBangla(
                          fontSize: 14,
                          fontWeight: _productId == null
                              ? FontWeight.w400
                              : FontWeight.w600,
                          color: ColorPalette.slate900,
                        ),
                      ),
                    ),
                    if (_productId != null)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.close,
                          color: ColorPalette.slate600,
                          size: 20,
                        ),
                        onPressed: () => _setProduct(null, null),
                      )
                    else
                      const Padding(
                        padding: EdgeInsets.only(right: 8),
                        child: Icon(
                          Icons.keyboard_arrow_down,
                          color: ColorPalette.slate600,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(AppStrings s) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(ColorPalette.tealAccent),
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 56, color: Colors.red[300]),
            const SizedBox(height: 12),
            Text(
              s.stockHistoryLoadFailed,
              style: GoogleFonts.anekBangla(
                fontSize: 16,
                color: ColorPalette.slate900,
              ),
            ),
            const SizedBox(height: 8),
            TextButton(onPressed: _load, child: Text(s.tryAgain)),
          ],
        ),
      );
    }

    if (_movements.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.history,
              size: 56,
              color: ColorPalette.slate600,
            ),
            const SizedBox(height: 12),
            Text(
              s.noStockMovements,
              style: GoogleFonts.anekBangla(
                fontSize: 16,
                color: ColorPalette.slate600,
              ),
            ),
          ],
        ),
      );
    }

    // Group by local calendar day (rows are already newest first).
    final items = <Widget>[];
    DateTime? currentDay;
    for (final m in _movements) {
      final t = m.createdAt;
      final day = DateTime(t.year, t.month, t.day);
      if (day != currentDay) {
        currentDay = day;
        items.add(_DayHeader(label: _dayHeader(s, day)));
      }
      items.add(
        _MovementTile(
          movement: m,
          typeLabel: _typeLabel(s, m.type),
          change: _num(s, m.quantityChange.abs()),
          before: m.qtyBefore == null ? null : _num(s, m.qtyBefore!),
          after: m.qtyAfter == null ? null : _num(s, m.qtyAfter!),
          time: _time(s, t),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: items,
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8, left: 4),
      child: Text(
        label,
        style: GoogleFonts.anekBangla(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: ColorPalette.slate600,
        ),
      ),
    );
  }
}

class _MovementTile extends StatelessWidget {
  const _MovementTile({
    required this.movement,
    required this.typeLabel,
    required this.change,
    required this.before,
    required this.after,
    required this.time,
  });

  final StockMovement movement;
  final String typeLabel;
  final String change;
  final String? before;
  final String? after;
  final String time;

  ({Color bg, Color fg}) get _typeColors {
    switch (movement.type) {
      case StockMovementType.sale:
        return (bg: const Color(0xFFDBEAFE), fg: const Color(0xFF1D4ED8));
      case StockMovementType.purchase:
        return (bg: const Color(0xFFDCFCE7), fg: ColorPalette.green600);
      case StockMovementType.saleReturn:
        return (bg: const Color(0xFFF3E8FF), fg: const Color(0xFF7E22CE));
      case StockMovementType.opening:
        return (bg: const Color(0xFFE0F2FE), fg: const Color(0xFF0369A1));
      case StockMovementType.recycleBin:
        return (bg: const Color(0xFFFEE2E2), fg: ColorPalette.red600);
      default:
        return (bg: const Color(0xFFFEF3C7), fg: const Color(0xFFB45309));
    }
  }

  @override
  Widget build(BuildContext context) {
    final increase = movement.quantityChange > 0;
    final changeColor = increase ? ColorPalette.green600 : ColorPalette.red600;
    final colors = _typeColors;
    final reason = [
      if (movement.referenceLabel?.isNotEmpty ?? false)
        '#${movement.referenceLabel}',
      if (movement.note?.isNotEmpty ?? false) movement.note!,
    ].join(' · ');

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ColorPalette.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: ColorPalette.slate200.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      movement.productName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.anekBangla(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: ColorPalette.slate900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.bg,
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: Text(
                            typeLabel,
                            style: GoogleFonts.anekBangla(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: colors.fg,
                            ),
                          ),
                        ),
                        if (reason.isNotEmpty)
                          Text(
                            reason,
                            style: GoogleFonts.anekBangla(
                              fontSize: 12,
                              color: ColorPalette.slate600,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${increase ? '+' : '−'}$change',
                    style: GoogleFonts.anekBangla(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: changeColor,
                    ),
                  ),
                  if (before != null && after != null)
                    Text(
                      '$before → $after',
                      style: GoogleFonts.anekBangla(
                        fontSize: 12,
                        color: ColorPalette.slate600,
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              if (movement.createdByName?.isNotEmpty ?? false) ...[
                const Icon(
                  Icons.person,
                  size: 14,
                  color: ColorPalette.slate600,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    movement.createdByName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.anekBangla(
                      fontSize: 12,
                      color: ColorPalette.slate600,
                    ),
                  ),
                ),
              ] else
                const Spacer(),
              Text(
                time,
                style: GoogleFonts.anekBangla(
                  fontSize: 12,
                  color: ColorPalette.slate600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProductChoice {
  const _ProductChoice(this.id, this.name);

  /// Null means "all products".
  final String? id;
  final String? name;
}

/// Bottom sheet listing the shop's products (local, offline-first) with a
/// name search; the first row clears the filter.
class _ProductPickerSheet extends StatefulWidget {
  const _ProductPickerSheet({required this.strings, this.selectedId});

  final AppStrings strings;
  final String? selectedId;

  @override
  State<_ProductPickerSheet> createState() => _ProductPickerSheetState();
}

class _ProductPickerSheetState extends State<_ProductPickerSheet> {
  late final Future<List<Product>> _products =
      ProductService().getAllProductsLocalOnly().first;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: media.size.height * 0.75,
        child: Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: ColorPalette.slate200,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Text(
                s.selectProduct,
                style: GoogleFonts.anekBangla(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: ColorPalette.slate900,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                onChanged: (v) =>
                    setState(() => _query = v.trim().toLowerCase()),
                style: GoogleFonts.anekBangla(fontSize: 14),
                decoration: InputDecoration(
                  hintText: s.searchByProductName,
                  hintStyle: GoogleFonts.anekBangla(
                    fontSize: 14,
                    color: ColorPalette.slate600,
                  ),
                  prefixIcon: const Icon(Icons.search, size: 20),
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: ColorPalette.slate200),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: ColorPalette.slate200),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: FutureBuilder<List<Product>>(
                future: _products,
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(
                          ColorPalette.tealAccent,
                        ),
                      ),
                    );
                  }
                  final products = snapshot.data!
                      .where((p) => p.id != null)
                      .where(
                        (p) =>
                            _query.isEmpty ||
                            (p.name ?? '').toLowerCase().contains(_query),
                      )
                      .toList()
                    ..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
                  return ListView.builder(
                    itemCount: products.length + 1,
                    itemBuilder: (context, i) {
                      if (i == 0) {
                        return _row(
                          context,
                          label: s.allProducts,
                          selected: widget.selectedId == null,
                          choice: const _ProductChoice(null, null),
                          bold: true,
                        );
                      }
                      final p = products[i - 1];
                      return _row(
                        context,
                        label: p.name ?? '',
                        selected: p.id == widget.selectedId,
                        choice: _ProductChoice(p.id, p.name),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context, {
    required String label,
    required bool selected,
    required _ProductChoice choice,
    bool bold = false,
  }) {
    return ListTile(
      dense: true,
      title: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.anekBangla(
          fontSize: 15,
          fontWeight: bold || selected ? FontWeight.w600 : FontWeight.w400,
          color: ColorPalette.slate900,
        ),
      ),
      trailing: selected
          ? const Icon(Icons.check, color: ColorPalette.tealAccent)
          : null,
      onTap: () => Navigator.of(context).pop(choice),
    );
  }
}
