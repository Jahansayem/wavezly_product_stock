import 'package:flutter/material.dart';
import 'package:wavezly/services/reports_service.dart';

/// Shared palette for the report screens.
class ReportColors {
  static const yellow = Color(0xFFF9C423);
  static const blue = Color(0xFF1E56D0);
  static const green = Color(0xFF16A34A);
  static const red = Color(0xFFDC2626);
  static const background = Color(0xFFF4F6F8);
  static const text = Color(0xFF1F2937);
  static const muted = Color(0xFF6B7280);
  static const border = Color(0xFFE5E7EB);
  static const highlight = Color(0xFFEEF2FF);
}

enum ReportPeriod { day, month, year, allTime, custom }

/// Bangla number/date formatting used by the reports.
class ReportFormat {
  static const _digits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

  static const _monthsShort = [
    'জানু',
    'ফেব',
    'মার্চ',
    'এপ্রিল',
    'মে',
    'জুন',
    'জুলাই',
    'আগ',
    'সেপ্ট',
    'অক্টো',
    'নভে',
    'ডিসে',
  ];

  static const _monthsFull = [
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

  static String digits(String value) {
    final buffer = StringBuffer();
    for (final ch in value.split('')) {
      final code = ch.codeUnitAt(0) - 48;
      buffer.write(code >= 0 && code <= 9 ? _digits[code] : ch);
    }
    return buffer.toString();
  }

  /// ৳১২,৫০০ — rounded, with thousands separators.
  static String currency(double amount) {
    final rounded = amount.round();
    final sign = rounded < 0 ? '-' : '';
    final value = rounded.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < value.length; i++) {
      if (i > 0 && (value.length - i) % 3 == 0) buffer.write(',');
      buffer.write(value[i]);
    }
    return '$sign৳${digits(buffer.toString())}';
  }

  static String date(DateTime date, {bool shortYear = false}) {
    final day = digits(date.day.toString().padLeft(2, '0'));
    final month = _monthsFull[date.month - 1];
    final year = shortYear
        ? digits((date.year % 100).toString().padLeft(2, '0'))
        : digits(date.year.toString());
    return '$day $month, $year';
  }

  static String shortDate(DateTime date) {
    final day = digits(date.day.toString().padLeft(2, '0'));
    return '$day ${_monthsShort[date.month - 1]} ${digits(date.year.toString())}';
  }

  static String monthYear(DateTime date) =>
      '${_monthsFull[date.month - 1]} ${digits(date.year.toString())}';
}

/// Holds the selected period and turns it into a [ReportDateRange].
class ReportPeriodController extends ChangeNotifier {
  ReportPeriodController({
    ReportPeriod period = ReportPeriod.month,
    DateTime? anchorDate,
    DateTimeRange? customRange,
  })  : _period = period,
        _anchorDate = anchorDate ?? DateTime.now(),
        _customRange = customRange;

  ReportPeriod _period;
  DateTime _anchorDate;
  DateTimeRange? _customRange;

  ReportPeriod get period => _period;

  ReportPeriodController copy() => ReportPeriodController(
        period: _period,
        anchorDate: _anchorDate,
        customRange: _customRange,
      );

  ReportDateRange get range {
    switch (_period) {
      case ReportPeriod.day:
        final start =
            DateTime(_anchorDate.year, _anchorDate.month, _anchorDate.day);
        return ReportDateRange(
          start: start,
          endExclusive: DateTime(start.year, start.month, start.day + 1),
        );
      case ReportPeriod.month:
        return ReportDateRange(
          start: DateTime(_anchorDate.year, _anchorDate.month),
          endExclusive: DateTime(_anchorDate.year, _anchorDate.month + 1),
        );
      case ReportPeriod.year:
        return ReportDateRange(
          start: DateTime(_anchorDate.year),
          endExclusive: DateTime(_anchorDate.year + 1),
        );
      case ReportPeriod.allTime:
        return const ReportDateRange();
      case ReportPeriod.custom:
        final custom = _customRange;
        if (custom == null) {
          return ReportDateRange(
            start: DateTime(_anchorDate.year, _anchorDate.month),
            endExclusive: DateTime(_anchorDate.year, _anchorDate.month + 1),
          );
        }
        return ReportDateRange(
          start: DateTime(
            custom.start.year,
            custom.start.month,
            custom.start.day,
          ),
          endExclusive: DateTime(
            custom.end.year,
            custom.end.month,
            custom.end.day + 1,
          ),
        );
    }
  }

  /// "০১ ডিসেম্বর, ২৬ - ৩১ ডিসেম্বর, ২৬"
  String get rangeLabel {
    if (_period == ReportPeriod.allTime) return 'সব সময়';
    final r = range;
    final start = r.start!;
    final end = r.endExclusive!.subtract(const Duration(days: 1));
    if (_period == ReportPeriod.day) return ReportFormat.date(start);
    return '${ReportFormat.date(start, shortYear: true)} - '
        '${ReportFormat.date(end, shortYear: true)}';
  }

  /// Short badge: "ডিসেম্বর ২০২৬", "২০২৬", "সব সময়" …
  String get badgeLabel {
    switch (_period) {
      case ReportPeriod.day:
        return ReportFormat.shortDate(_anchorDate);
      case ReportPeriod.month:
        return ReportFormat.monthYear(_anchorDate);
      case ReportPeriod.year:
        return ReportFormat.digits(_anchorDate.year.toString());
      case ReportPeriod.allTime:
        return 'সব সময়';
      case ReportPeriod.custom:
        return 'কাস্টম';
    }
  }

  bool get canShift => _period != ReportPeriod.allTime;

  /// Returns false when the user cancels the custom date picker.
  Future<bool> select(BuildContext context, ReportPeriod period) async {
    if (period == ReportPeriod.custom) {
      final current = range;
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime.now().add(const Duration(days: 365)),
        initialDateRange: _customRange ??
            DateTimeRange(
              start: current.start ?? DateTime.now(),
              end: (current.endExclusive ?? DateTime.now())
                  .subtract(const Duration(days: 1)),
            ),
        builder: (context, child) => Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: ReportColors.blue,
              onSurface: ReportColors.text,
            ),
          ),
          child: child!,
        ),
      );
      if (picked == null) return false;
      _customRange = picked;
      _anchorDate = picked.start;
    }
    _period = period;
    notifyListeners();
    return true;
  }

  void shift(int direction) {
    switch (_period) {
      case ReportPeriod.day:
        _anchorDate = DateTime(
          _anchorDate.year,
          _anchorDate.month,
          _anchorDate.day + direction,
        );
        break;
      case ReportPeriod.month:
        _anchorDate = DateTime(_anchorDate.year, _anchorDate.month + direction);
        break;
      case ReportPeriod.year:
        _anchorDate = DateTime(_anchorDate.year + direction);
        break;
      case ReportPeriod.custom:
        final custom = _customRange;
        if (custom == null) {
          _anchorDate =
              DateTime(_anchorDate.year, _anchorDate.month + direction);
        } else {
          final days = custom.duration.inDays + 1;
          _customRange = DateTimeRange(
            start: custom.start.add(Duration(days: days * direction)),
            end: custom.end.add(Duration(days: days * direction)),
          );
          _anchorDate = _customRange!.start;
        }
        break;
      case ReportPeriod.allTime:
        return;
    }
    notifyListeners();
  }
}

/// Date card with prev/next arrows plus the period chips.
class ReportPeriodBar extends StatelessWidget {
  const ReportPeriodBar({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  final ReportPeriodController controller;
  final VoidCallback onChanged;

  static const _chips = [
    (ReportPeriod.day, 'দিন'),
    (ReportPeriod.month, 'মাস'),
    (ReportPeriod.year, 'বছর'),
    (ReportPeriod.allTime, 'সব সময়'),
    (ReportPeriod.custom, 'কাস্টম'),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          child: ReportCard(
            child: SizedBox(
              height: 56,
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'আগের',
                    icon: const Icon(Icons.chevron_left),
                    color: ReportColors.text,
                    onPressed: controller.canShift
                        ? () {
                            controller.shift(-1);
                            onChanged();
                          }
                        : null,
                  ),
                  Expanded(
                    child: Text(
                      controller.rangeLabel,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: ReportColors.text,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'পরের',
                    icon: const Icon(Icons.chevron_right),
                    color: ReportColors.text,
                    onPressed: controller.canShift
                        ? () {
                            controller.shift(1);
                            onChanged();
                          }
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              for (final chip in _chips)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _PeriodChip(
                    label: chip.$2,
                    showIcon: chip.$1 == ReportPeriod.custom,
                    selected: controller.period == chip.$1,
                    onTap: () async {
                      final changed = await controller.select(context, chip.$1);
                      if (changed) onChanged();
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PeriodChip extends StatelessWidget {
  const _PeriodChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.showIcon = false,
  });

  final String label;
  final bool selected;
  final bool showIcon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? ReportColors.highlight : Colors.white,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? ReportColors.blue : ReportColors.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showIcon) ...[
                Icon(
                  Icons.calendar_month_outlined,
                  size: 16,
                  color: selected ? ReportColors.blue : ReportColors.text,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? ReportColors.blue : ReportColors.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// White rounded card used across the report screens.
class ReportCard extends StatelessWidget {
  const ReportCard({
    super.key,
    required this.child,
    this.padding,
    this.color = Colors.white,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ReportColors.border),
      ),
      child: child,
    );
  }
}

/// Yellow header bar shared by the report screens.
class ReportHeader extends StatelessWidget {
  const ReportHeader({super.key, required this.title, this.actions = const []});

  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      color: ReportColors.yellow,
      child: Row(
        children: [
          IconButton(
            tooltip: 'ফিরে যান',
            icon: const Icon(Icons.arrow_back, color: ReportColors.text),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: ReportColors.text,
              ),
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// Scaffold for the simple list reports: header, period bar, and a body
/// loaded through [load] for the selected range.
class PeriodReportScaffold<T> extends StatefulWidget {
  const PeriodReportScaffold({
    super.key,
    required this.title,
    required this.controller,
    required this.load,
    required this.isEmpty,
    required this.builder,
    this.emptyMessage = 'এই সময়ে কোনো তথ্য নেই',
    this.emptyIcon = Icons.inbox_outlined,
  });

  final String title;
  final ReportPeriodController controller;
  final Future<T> Function(ReportDateRange range) load;
  final bool Function(T data) isEmpty;
  final List<Widget> Function(BuildContext context, T data) builder;
  final String emptyMessage;
  final IconData emptyIcon;

  @override
  State<PeriodReportScaffold<T>> createState() =>
      _PeriodReportScaffoldState<T>();
}

class _PeriodReportScaffoldState<T> extends State<PeriodReportScaffold<T>> {
  T? _data;
  bool _loading = true;
  bool _failed = false;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final data = await widget.load(widget.controller.range);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      backgroundColor: ReportColors.background,
      body: SafeArea(
        child: Column(
          children: [
            ReportHeader(title: widget.title),
            Expanded(
              child: RefreshIndicator(
                color: ReportColors.blue,
                onRefresh: _reload,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    ReportPeriodBar(
                      controller: widget.controller,
                      onChanged: _reload,
                    ),
                    const SizedBox(height: 12),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.only(top: 80),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: ReportColors.blue,
                          ),
                        ),
                      )
                    else if (_failed)
                      const ReportEmptyState(
                        icon: Icons.error_outline,
                        message: 'রিপোর্ট লোড করা যায়নি',
                      )
                    else if (data == null || widget.isEmpty(data))
                      ReportEmptyState(
                        icon: widget.emptyIcon,
                        message: widget.emptyMessage,
                      )
                    else
                      ...widget.builder(context, data),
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

class ReportEmptyState extends StatelessWidget {
  const ReportEmptyState({
    super.key,
    required this.icon,
    required this.message,
  });

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 64, 24, 24),
      child: Column(
        children: [
          Icon(icon, size: 56, color: const Color(0xFFD1D5DB)),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: ReportColors.muted),
          ),
        ],
      ),
    );
  }
}

/// Label/value line for statement-style cards.
class ReportValueLine extends StatelessWidget {
  const ReportValueLine({
    super.key,
    required this.label,
    required this.value,
    this.color = ReportColors.text,
    this.bold = false,
    this.caption,
  });

  final String label;
  final String value;
  final Color color;
  final bool bold;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: bold ? 16 : 14,
                    fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                    color: ReportColors.text,
                  ),
                ),
                if (caption != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      caption!,
                      style: const TextStyle(
                        fontSize: 11,
                        color: ReportColors.muted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: bold ? 18 : 14,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
