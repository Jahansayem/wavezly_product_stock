import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/utils/color_palette.dart';

/// The periods offered under an [HkDateRangeBar].
enum HkPeriod { day, month, year, allTime, custom }

/// Date bounds for an [HkPeriod]. A null bound means "unbounded" (all-time).
abstract final class HkPeriodRange {
  /// The range of [p] that contains [now]. All-time and custom → nulls
  /// (custom ranges come from a date picker).
  static ({DateTime? start, DateTime? end}) current(HkPeriod p, DateTime now) =>
      switch (p) {
        HkPeriod.day => (
            start: DateTime(now.year, now.month, now.day),
            end: DateTime(now.year, now.month, now.day, 23, 59, 59),
          ),
        HkPeriod.month => (
            start: DateTime(now.year, now.month, 1),
            end: DateTime(now.year, now.month + 1, 0, 23, 59, 59),
          ),
        HkPeriod.year => (
            start: DateTime(now.year, 1, 1),
            end: DateTime(now.year, 12, 31, 23, 59, 59),
          ),
        HkPeriod.allTime || HkPeriod.custom => (start: null, end: null),
      };

  /// Whether ‹ › can step [p].
  static bool canStep(HkPeriod p) =>
      p == HkPeriod.day || p == HkPeriod.month || p == HkPeriod.year;

  /// The day / month / year before (dir -1) or after (dir 1) the one that
  /// starts at [start]. Other periods return [start]'s own range unchanged.
  static ({DateTime? start, DateTime? end}) step(
      HkPeriod p, DateTime start, int dir) {
    final anchor = switch (p) {
      HkPeriod.day => DateTime(start.year, start.month, start.day + dir),
      HkPeriod.month => DateTime(start.year, start.month + dir, 1),
      HkPeriod.year => DateTime(start.year + dir, 1, 1),
      _ => start,
    };
    return current(p, anchor);
  }

  /// Whether the range [start]..[end] contains [now].
  static bool contains(DateTime? start, DateTime? end, DateTime now) =>
      (start == null || !now.isBefore(start)) &&
      (end == null || !now.isAfter(end));
}

/// One full-width row of 5 equal segments: দিন / মাস / বছর / সব সময় /
/// 📅 কাস্টম. Each is drawn 30dp tall (radius 6) inside a 48dp tap height.
/// Selected = primary fill + white bold text; unselected = white + grey
/// border.
class HkPeriodChips extends StatelessWidget {
  const HkPeriodChips({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final HkPeriod selected;
  final ValueChanged<HkPeriod> onChanged;

  static String labelOf(AppStrings s, HkPeriod p) => switch (p) {
        HkPeriod.day => s.periodDay,
        HkPeriod.month => s.periodMonth,
        HkPeriod.year => s.periodYear,
        HkPeriod.allTime => s.periodAllTime,
        HkPeriod.custom => s.periodCustom,
      };

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.maybeOf(context);
    return Row(
      children: [
        for (final p in HkPeriod.values) ...[
          if (p != HkPeriod.day) const SizedBox(width: 4),
          Expanded(
            child: _Segment(
              key: ValueKey(p),
              label: labelOf(strings, p),
              icon: p == HkPeriod.custom ? Icons.calendar_month : null,
              selected: p == selected,
              onTap: () => onChanged(p),
            ),
          ),
        ],
      ],
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? ColorPalette.surface : AppTheme.textPrimary;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: HkSize.chipTap,
          child: Center(
            child: Container(
              height: HkSize.chip,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? ColorPalette.primary : ColorPalette.surface,
                borderRadius: BorderRadius.circular(HkRadius.chip),
                border: Border.all(
                  color: selected ? ColorPalette.primary : ColorPalette.gray300,
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(
                          icon,
                          size: 14,
                          color: selected
                              ? ColorPalette.surface
                              : ColorPalette.danger,
                        ),
                        const SizedBox(width: 2),
                      ],
                      Text(
                        label,
                        style: HkText.body.copyWith(
                          fontSize: 13,
                          height: 1.2,
                          color: fg,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
