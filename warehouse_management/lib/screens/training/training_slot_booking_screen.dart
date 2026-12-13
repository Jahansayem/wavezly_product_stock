import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/services/training_booking_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/support_launcher.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/widgets/hk/hk_icon.dart';

/// Opens [TrainingSlotBookingScreen]. Resolves to true when a slot was
/// booked (or the user turned out to have one already), so the caller can
/// refresh; the success snackbar is shown here.
Future<bool> openTrainingSlotBooking(
  BuildContext context, {
  TrainingBookingService? service,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final s = AppStrings.maybeOf(context);
  final outcome = await Navigator.of(context).push<TrainingBookingOutcome>(
    MaterialPageRoute(
      builder: (_) => TrainingSlotBookingScreen(service: service),
    ),
  );
  if (outcome == null) return false;
  messenger?.showSnackBar(
    SnackBar(
      content: Text(
        outcome == TrainingBookingOutcome.alreadyBooked
            ? s.slotAlreadyBooked
            : s.slotBookedSnack,
      ),
    ),
  );
  return true;
}

/// "যোগাযোগ করুন › স্লট বুক করুন": pick a day, then a time window, confirm
/// the number to call, book. Pops with the [TrainingBookingOutcome] once a
/// booking exists (booked or alreadyBooked); back pops null.
class TrainingSlotBookingScreen extends StatefulWidget {
  const TrainingSlotBookingScreen({super.key, this.service});

  /// Defaults to a new [TrainingBookingService].
  final TrainingBookingService? service;

  @override
  State<TrainingSlotBookingScreen> createState() =>
      _TrainingSlotBookingScreenState();
}

enum _Load { loading, ready, offline, failed }

class _TrainingSlotBookingScreenState extends State<TrainingSlotBookingScreen> {
  late final TrainingBookingService _service =
      widget.service ?? TrainingBookingService();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _note = TextEditingController();

  _Load _load = _Load.loading;
  List<TrainingSlot> _slots = const [];
  DateTime? _day;
  TrainingSlot? _slot;
  bool _sending = false;
  String? _phoneError;

  @override
  void initState() {
    super.initState();
    _service.userPhone().then((p) {
      if (mounted && _phone.text.isEmpty && p != null) _phone.text = p;
    });
    _fetch();
  }

  @override
  void dispose() {
    _phone.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _fetch({bool keepSelection = false}) async {
    setState(() => _load = _Load.loading);
    final slots = await _service.availability();
    if (!mounted) return;
    if (slots == null) {
      final online = await _service.isOnline();
      if (mounted) setState(() => _load = online ? _Load.failed : _Load.offline);
      return;
    }
    final days = _daysOf(slots);
    DateTime? day = keepSelection ? _day : null;
    if (day == null || !days.contains(day)) {
      day = days.cast<DateTime?>().firstWhere(
            (d) => slots.any((s) => _sameDay(s.date, d!) && !s.isFull),
            orElse: () => days.isEmpty ? null : days.first,
          );
    }
    setState(() {
      _slots = slots;
      _day = day;
      _slot = null;
      _load = _Load.ready;
    });
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static List<DateTime> _daysOf(List<TrainingSlot> slots) {
    final days = <DateTime>[];
    for (final s in slots) {
      if (!days.any((d) => _sameDay(d, s.date))) days.add(s.date);
    }
    return days;
  }

  bool get _phoneValid {
    final digits = _phone.text.replaceAll(RegExp('[^0-9]'), '');
    return digits.length >= 11 && digits.length <= 13;
  }

  Future<void> _submit() async {
    final slot = _slot;
    if (slot == null || _sending) return;
    final s = AppStrings.maybeOf(context);
    if (!_phoneValid) {
      setState(() => _phoneError = s.slotPhoneInvalid);
      return;
    }
    setState(() {
      _phoneError = null;
      _sending = true;
    });
    final outcome = await _service.book(
      slot,
      phone: TrainingBookingService.normalizePhone(_phone.text),
      note: _note.text,
    );
    if (!mounted) return;
    setState(() => _sending = false);
    switch (outcome) {
      case TrainingBookingOutcome.booked:
      case TrainingBookingOutcome.alreadyBooked:
        Navigator.of(context).pop(outcome);
      case TrainingBookingOutcome.slotFull:
      case TrainingBookingOutcome.slotUnavailable:
        _snack(outcome == TrainingBookingOutcome.slotFull
            ? s.slotTakenSnack
            : s.slotGoneSnack);
        await _fetch(keepSelection: true);
      case TrainingBookingOutcome.offline:
        _snack(s.trainingBookOffline);
      case TrainingBookingOutcome.failed:
        _snack(s.trainingBookFailed);
    }
  }

  void _snack(String text) => ScaffoldMessenger.maybeOf(context)
      ?.showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.maybeOf(context);
    return Scaffold(
      backgroundColor: ColorPalette.canvas,
      appBar: HkAppBar(title: s.slotScreenTitle),
      body: switch (_load) {
        _Load.loading => const Center(child: CircularProgressIndicator()),
        _Load.offline => _Message(
            title: s.slotOfflineTitle,
            body: s.slotOfflineBody,
            action: s.slotRetry,
            onAction: _fetch,
          ),
        _Load.failed => _Message(
            title: s.slotLoadFailedTitle,
            body: s.slotLoadFailedBody,
            action: s.slotRetry,
            onAction: _fetch,
          ),
        _Load.ready when _slots.isEmpty => _Message(
            title: s.slotNoneTitle,
            body: s.slotNoneBody,
            action: s.slotCallUs,
            onAction: () => SupportLauncher.callSupport(context),
          ),
        _Load.ready => _form(s),
      },
      bottomNavigationBar: _load == _Load.ready && _slots.isNotEmpty
          ? HkBottomActionBar(
              children: [
                HkPrimaryButton(
                  key: const ValueKey('slot-book'),
                  label: s.slotBookButton,
                  onPressed: _slot == null || _sending ? null : _submit,
                ),
              ],
            )
          : null,
    );
  }

  Widget _form(AppStrings s) {
    final days = _daysOf(_slots);
    final day = _day;
    final daySlots = day == null
        ? const <TrainingSlot>[]
        : _slots.where((x) => _sameDay(x.date, day)).toList();
    final dayFull = daySlots.isNotEmpty && daySlots.every((x) => x.isFull);

    return ListView(
      padding: const EdgeInsets.all(HkSpace.screenMargin),
      children: [
        _Section(
          child: Row(
            children: [
              const HkIcon(HkIcons.consult, size: 56),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  s.slotIntro,
                  style: HkText.body.copyWith(height: 1.4),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: HkSpace.gap),
        _Section(
          title: s.slotPickDay,
          child: SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: days.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final d = days[i];
                final full = _slots
                    .where((x) => _sameDay(x.date, d))
                    .every((x) => x.isFull);
                return _DayChip(
                  key: ValueKey('slot-day-$i'),
                  top: i == 0 && _sameDay(d, DateTime.now())
                      ? s.slotToday
                      : i <= 1 &&
                              _sameDay(d,
                                  DateTime.now().add(const Duration(days: 1)))
                          ? s.slotTomorrow
                          : s.weekdayShort(d),
                  bottom: s.dayMonth(d),
                  selected: day != null && _sameDay(d, day),
                  dimmed: full,
                  onTap: () => setState(() {
                    _day = d;
                    _slot = null;
                  }),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: HkSpace.gap),
        _Section(
          title: s.slotPickTime,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (dayFull)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    s.slotDayFull,
                    style: HkText.body.copyWith(
                      fontSize: 13,
                      color: ColorPalette.red600,
                    ),
                  ),
                ),
              for (final x in daySlots)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _SlotTile(
                    key: ValueKey('slot-${x.slotId}'),
                    label: s.slotWindow(x.startMinutes, x.endMinutes),
                    caption: x.isFull ? s.slotFull : s.slotFreeCount(x.free),
                    full: x.isFull,
                    selected: _slot == x,
                    onTap: x.isFull ? null : () => setState(() => _slot = x),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: HkSpace.gap),
        _Section(
          title: s.slotPhoneLabel,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const ValueKey('slot-phone'),
                controller: _phone,
                keyboardType: TextInputType.phone,
                maxLength: 20,
                style: HkText.body.copyWith(fontSize: 16),
                decoration: InputDecoration(
                  counterText: '',
                  errorText: _phoneError,
                  prefixIcon: const Icon(
                    Icons.call_outlined,
                    color: ColorPalette.gray500,
                  ),
                ),
                onChanged: (_) {
                  if (_phoneError != null) setState(() => _phoneError = null);
                },
              ),
              const SizedBox(height: 16),
              Text(s.slotNoteLabel, style: HkText.statSmall),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('slot-note'),
                controller: _note,
                maxLength: 300,
                minLines: 2,
                maxLines: 4,
                style: HkText.body,
                decoration: InputDecoration(hintText: s.slotNoteHint),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// White card with an optional section title.
class _Section extends StatelessWidget {
  const _Section({this.title, required this.child});

  final String? title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(HkSpace.cardPadding),
      decoration: BoxDecoration(
        color: ColorPalette.surface,
        borderRadius: BorderRadius.circular(HkRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Text(title!, style: HkText.stat),
            const SizedBox(height: 10),
          ],
          child,
        ],
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    super.key,
    required this.top,
    required this.bottom,
    required this.selected,
    required this.dimmed,
    required this.onTap,
  });

  final String top;
  final String bottom;
  final bool selected;
  final bool dimmed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected
        ? Colors.white
        : dimmed
            ? ColorPalette.gray400
            : ColorPalette.gray800;
    return Material(
      color: selected ? ColorPalette.primary : ColorPalette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(HkRadius.button),
        side: BorderSide(
          color: selected ? ColorPalette.primary : ColorPalette.gray300,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(HkRadius.button),
        child: SizedBox(
          width: 80,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                top,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: HkText.body.copyWith(fontSize: 13, color: fg),
              ),
              const SizedBox(height: 2),
              Text(
                bottom,
                maxLines: 1,
                style: HkText.stat.copyWith(fontSize: 15, color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlotTile extends StatelessWidget {
  const _SlotTile({
    super.key,
    required this.label,
    required this.caption,
    required this.full,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String caption;
  final bool full;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final border = selected
        ? ColorPalette.primary
        : full
            ? ColorPalette.gray200
            : ColorPalette.gray300;
    return Material(
      color: selected
          ? ColorPalette.blue50
          : full
              ? ColorPalette.gray50
              : ColorPalette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(HkRadius.button),
        side: BorderSide(color: border, width: selected ? 1.5 : 1),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(HkRadius.button),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: selected
                      ? ColorPalette.primary
                      : full
                          ? ColorPalette.gray300
                          : ColorPalette.gray400,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: HkText.body.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: full ? ColorPalette.gray400 : ColorPalette.gray900,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  caption,
                  style: HkText.body.copyWith(
                    fontSize: 13,
                    color: full ? ColorPalette.red600 : ColorPalette.green600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Offline / no-slots state.
class _Message extends StatelessWidget {
  const _Message({
    required this.title,
    required this.body,
    required this.action,
    required this.onAction,
  });

  final String title;
  final String body;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const HkIcon(HkIcons.consult, size: 96),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: HkText.title),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: HkText.body.copyWith(color: ColorPalette.gray600),
            ),
            const SizedBox(height: 20),
            HkPrimaryButton(label: action, onPressed: onAction),
          ],
        ),
      ),
    );
  }
}
