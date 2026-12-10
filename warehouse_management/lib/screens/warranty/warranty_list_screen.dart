import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/warranty.dart';
import 'package:wavezly/screens/warranty/warranty_form_sheet.dart';
import 'package:wavezly/services/warranty_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';

enum _Period { day, month, year, all, custom }

const Color _green = Color(0xFF16A34A);
const Color _amber = Color(0xFFF59E0B);
const Color _red = Color(0xFFDC2626);

/// Warranty tracker (ওয়ারেন্টি): every warrantied unit, split into
/// সক্রিয় / শীঘ্রই শেষ (<30 days) / মেয়াদ শেষ tabs, filtered by sale date
/// and a search. Reads the local `warranties` table (offline-first).
///
/// Pass [productId] (and [productName]) to open it filtered to one product,
/// e.g. from the product details screen.
class WarrantyListScreen extends StatefulWidget {
  const WarrantyListScreen({super.key, this.productId, this.productName});

  final String? productId;
  final String? productName;

  @override
  State<WarrantyListScreen> createState() => _WarrantyListScreenState();
}

class _WarrantyListScreenState extends State<WarrantyListScreen> {
  final WarrantyService _service = WarrantyService();
  final TextEditingController _searchController = TextEditingController();

  StreamSubscription<int>? _changesSub;
  Timer? _searchDebounce;

  // Warranties last for months or years: show every sale date by default.
  _Period _period = _Period.all;
  DateTime _anchor = DateTime.now();
  DateTimeRange? _customRange;
  WarrantyBucket _tab = WarrantyBucket.active;
  String? _productId;
  String? _productName;

  List<Warranty> _warranties = const [];
  bool _loading = true;
  Object? _error;
  int _loadToken = 0;

  @override
  void initState() {
    super.initState();
    _productId = widget.productId;
    _productName = widget.productName;
    _changesSub = _service.watchChanges().listen((_) => _load());
    _load();
  }

  @override
  void dispose() {
    _changesSub?.cancel();
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- data

  /// [start, end) of the selected sale-date period, or null for all time.
  DateTimeRange? get _range {
    final a = _anchor;
    switch (_period) {
      case _Period.day:
        return DateTimeRange(
          start: DateTime(a.year, a.month, a.day),
          end: DateTime(a.year, a.month, a.day + 1),
        );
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
      _loading = _warranties.isEmpty;
      _error = null;
    });
    try {
      final range = _range;
      final rows = await _service.getWarranties(
        soldFrom: range?.start,
        soldTo: range?.end,
        productId: _productId,
        search: _searchController.text,
      );
      if (!mounted || token != _loadToken) return;
      setState(() {
        _warranties = rows;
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

  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), _load);
    setState(() {}); // show / hide the clear button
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

  bool get _canStep =>
      _period == _Period.day ||
      _period == _Period.month ||
      _period == _Period.year;

  bool get _canStepForward {
    final range = _range;
    return _canStep && range != null && range.end.isBefore(DateTime.now());
  }

  void _clearProduct() {
    setState(() {
      _productId = null;
      _productName = null;
    });
    _load();
  }

  Future<void> _openClaim(Warranty w) async {
    final s = AppStrings.of(context);
    final saved = await showWarrantyClaimSheet(context, w);
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.warrantyClaimSaved)));
    }
  }

  Future<void> _openAdd() async {
    final s = AppStrings.of(context);
    final saved = await showWarrantyFormSheet(
      context,
      productId: _productId,
      productName: _productName,
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.warrantySaved)));
    }
  }

  // ---------------------------------------------------------- formatting

  String _loc(AppStrings s) => s.isEnglish ? 'en' : 'bn';

  String _num(AppStrings s, int n) =>
      s.isEnglish ? '$n' : NumberFormatter.formatIntToBengali(n);

  String _date(AppStrings s, DateTime d) =>
      DateFormat('dd MMM, yy', _loc(s)).format(d);

  String _rangeLabel(AppStrings s) {
    final range = _range;
    if (range == null) return s.periodAllTime;
    final loc = _loc(s);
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

  String _periodLabel(AppStrings s, Warranty w) {
    // Day-based warranties are stored as rounded-up months; show the real
    // length when the dates say it is not whole months.
    final days = w.expiresAt.difference(w.soldAt).inDays;
    if (w.periodMonths <= 0 || days < 28) {
      return '${_num(s, days)} ${s.isEnglish ? 'days' : 'দিন'}';
    }
    if (w.periodMonths % 12 == 0) {
      final y = w.periodMonths ~/ 12;
      return '${_num(s, y)} ${s.isEnglish ? (y == 1 ? 'year' : 'years') : 'বছর'}';
    }
    return '${_num(s, w.periodMonths)} ${s.isEnglish ? 'months' : 'মাস'}';
  }

  // --------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final now = DateTime.now();
    final counts = <WarrantyBucket, int>{
      for (final b in WarrantyBucket.values) b: 0,
    };
    for (final w in _warranties) {
      counts[w.bucketAt(now)] = counts[w.bucketAt(now)]! + 1;
    }
    final visible =
        _warranties.where((w) => w.bucketAt(now) == _tab).toList();
    if (_tab == WarrantyBucket.expired) {
      // Most recently expired first.
      visible.sort((a, b) => b.expiresAt.compareTo(a.expiresAt));
    }

    return Theme(
      data: Theme.of(context).copyWith(
        textTheme: GoogleFonts.anekBanglaTextTheme(Theme.of(context).textTheme),
      ),
      child: Scaffold(
        backgroundColor: ColorPalette.gray100,
        body: Column(
          children: [
            _buildAppBar(s),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: _buildFilters(s, counts)),
                    ..._buildList(s, visible, now),
                    const SliverToBoxAdapter(child: SizedBox(height: 16)),
                  ],
                ),
              ),
            ),
            _buildAddButton(s),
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
              s.warrantyTitle,
              style: GoogleFonts.anekBangla(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({required Widget child, EdgeInsets? padding}) {
    return Container(
      padding: padding ?? const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ColorPalette.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ColorPalette.slate200),
      ),
      child: child,
    );
  }

  Widget _buildFilters(AppStrings s, Map<WarrantyBucket, int> counts) {
    final periods = <(_Period, String)>[
      (_Period.day, s.periodDay),
      (_Period.month, s.periodMonth),
      (_Period.year, s.periodYear),
      (_Period.all, s.periodAllTime),
      (_Period.custom, s.periodCustom),
    ];
    final tabs = <(WarrantyBucket, String)>[
      (WarrantyBucket.active, s.warrantyTabActive),
      (WarrantyBucket.expiringSoon, s.warrantyTabExpiringSoon),
      (WarrantyBucket.expired, s.warrantyTabExpired),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Range label with prev / next
          _card(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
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
          ),
          const SizedBox(height: 12),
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
                                  ? ColorPalette.tealAccent
                                  : ColorPalette.slate600,
                            )
                          : null,
                      label: Text(label),
                      selected: _period == period,
                      onSelected: (_) => _setPeriod(period),
                      showCheckmark: false,
                      selectedColor:
                          ColorPalette.tealAccent.withValues(alpha: 0.12),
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
                            ? ColorPalette.tealAccent
                            : ColorPalette.slate900,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Status tabs (segmented)
          _card(
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                for (final (bucket, label) in tabs)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _tab = bucket),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: _tab == bucket
                              ? ColorPalette.tealAccent
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          counts[bucket]! > 0
                              ? '$label (${_num(s, counts[bucket]!)})'
                              : label,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.anekBangla(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _tab == bucket
                                ? Colors.white
                                : ColorPalette.slate900,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Search
          _card(
            padding: EdgeInsets.zero,
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              style: GoogleFonts.anekBangla(fontSize: 15),
              decoration: InputDecoration(
                hintText: s.warrantySearchHint,
                hintStyle: GoogleFonts.anekBangla(
                  fontSize: 15,
                  color: ColorPalette.slate600,
                ),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close, size: 20),
                        onPressed: () {
                          _searchController.clear();
                          _onSearchChanged('');
                        },
                      ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          if (_productId != null) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: InputChip(
                avatar: const Icon(Icons.inventory_2_outlined, size: 16),
                label: Text(_productName ?? s.selectProduct),
                onDeleted: _clearProduct,
                backgroundColor: ColorPalette.white,
                side: const BorderSide(color: ColorPalette.tealAccent),
                labelStyle: GoogleFonts.anekBangla(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: ColorPalette.slate900,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildList(AppStrings s, List<Warranty> visible, DateTime now) {
    if (_loading) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: CircularProgressIndicator(
              valueColor:
                  AlwaysStoppedAnimation<Color>(ColorPalette.tealAccent),
            ),
          ),
        ),
      ];
    }
    if (_error != null || visible.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _error != null ? Icons.error_outline : Icons.verified_outlined,
                  size: 56,
                  color: ColorPalette.slate200,
                ),
                const SizedBox(height: 12),
                Text(
                  _error != null ? '$_error' : s.warrantyEmpty,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.anekBangla(
                    fontSize: 15,
                    color: ColorPalette.slate600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        sliver: SliverList.separated(
          itemCount: visible.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, i) => _buildWarrantyCard(s, visible[i], now),
        ),
      ),
    ];
  }

  Widget _buildWarrantyCard(AppStrings s, Warranty w, DateTime now) {
    final bucket = w.bucketAt(now);
    final color = switch (bucket) {
      WarrantyBucket.active => _green,
      WarrantyBucket.expiringSoon => _amber,
      WarrantyBucket.expired => _red,
    };
    final statusLabel = w.isClaimed
        ? s.warrantyClaimed
        : switch (bucket) {
            WarrantyBucket.active => s.warrantyTabActive,
            WarrantyBucket.expiringSoon => s.warrantyTabExpiringSoon,
            WarrantyBucket.expired => s.warrantyTabExpired,
          };
    final statusColor = w.isClaimed ? ColorPalette.tealAccent : color;
    final daysLeft = w.daysLeftAt(now);
    final customer = [
      if ((w.customerName ?? '').isNotEmpty) w.customerName!,
      if ((w.customerPhone ?? '').isNotEmpty)
        s.isEnglish
            ? w.customerPhone!
            : NumberFormatter.englishToBengali(w.customerPhone!),
    ].join(' • ');

    TextStyle label() => GoogleFonts.anekBangla(
          fontSize: 12,
          color: ColorPalette.slate600,
        );
    TextStyle value() => GoogleFonts.anekBangla(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: ColorPalette.slate900,
        );

    return _card(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  w.productName,
                  style: GoogleFonts.anekBangla(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: ColorPalette.slate900,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  statusLabel,
                  style: GoogleFonts.anekBangla(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          if ((w.serial ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('SN: ${w.serial}', style: label().copyWith(fontSize: 13)),
            ),
          if (customer.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  const Icon(Icons.person_outline,
                      size: 16, color: ColorPalette.slate600),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(customer,
                        style: label().copyWith(fontSize: 13),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: ColorPalette.slate200),
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.warrantySoldOn, style: label()),
                    Text(_date(s, w.soldAt), style: value()),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.warrantyPeriod, style: label()),
                    Text(_periodLabel(s, w), style: value()),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(s.warrantyExpiresOn, style: label()),
                    Text(_date(s, w.expiresAt), style: value()),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(100),
            child: LinearProgressIndicator(
              value: bucket == WarrantyBucket.expired
                  ? 1
                  : w.remainingFractionAt(now),
              minHeight: 8,
              backgroundColor: ColorPalette.slate200,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  bucket == WarrantyBucket.expired
                      ? s.warrantyExpiredLabel
                      : '${_num(s, daysLeft)} ${s.warrantyDaysLeft}',
                  style: label().copyWith(
                    fontSize: 13,
                    color: bucket == WarrantyBucket.active
                        ? ColorPalette.slate600
                        : color,
                    fontWeight: bucket == WarrantyBucket.active
                        ? FontWeight.w400
                        : FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => _openClaim(w),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                  foregroundColor: ColorPalette.tealAccent,
                ),
                child: Text(
                  s.warrantyClaim,
                  style: GoogleFonts.anekBangla(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAddButton(AppStrings s) {
    return Container(
      color: ColorPalette.white,
      padding: EdgeInsets.fromLTRB(
          16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: ElevatedButton(
          onPressed: _openAdd,
          style: ElevatedButton.styleFrom(
            backgroundColor: ColorPalette.tealAccent,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(
            s.warrantyAdd,
            style: GoogleFonts.anekBangla(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
