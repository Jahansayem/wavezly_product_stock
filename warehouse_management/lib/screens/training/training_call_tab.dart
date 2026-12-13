import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/screens/training/training_slot_booking_screen.dart';
import 'package:wavezly/services/training_booking_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/support_launcher.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/widgets/hk/hk_icon.dart';

/// প্রশিক্ষণ কল: illustration, title, the support number (tap to dial) and
/// "স্লট বুক করুন", which opens [TrainingSlotBookingScreen]. While the user
/// has an open booking, it is shown instead, with a cancel button.
class TrainingCallTab extends StatefulWidget {
  const TrainingCallTab({super.key, this.service});

  /// Defaults to a new [TrainingBookingService].
  final TrainingBookingService? service;

  @override
  State<TrainingCallTab> createState() => _TrainingCallTabState();
}

class _TrainingCallTabState extends State<TrainingCallTab>
    with AutomaticKeepAliveClientMixin {
  late final TrainingBookingService _service =
      widget.service ?? TrainingBookingService();
  late final TapGestureRecognizer _dial = TapGestureRecognizer()
    ..onTap = () => SupportLauncher.callSupport(context);

  TrainingBooking? _booking;
  bool _busy = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _dial.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final booking = await _service.openBooking();
    if (mounted) {
      setState(() {
        _booking = booking;
        _busy = false;
      });
    }
  }

  Future<void> _book() async {
    final booked = await openTrainingSlotBooking(context, service: _service);
    if (booked) await _refresh();
  }

  Future<void> _cancel() async {
    final s = AppStrings.maybeOf(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.slotCancelConfirmTitle, style: HkText.title),
        content: Text(s.slotCancelConfirmBody, style: HkText.body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.slotCancelKeep),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: ColorPalette.red600),
            child: Text(s.slotCancelYes),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final cancelled = await _service.cancel();
    if (!mounted) return;
    setState(() {
      if (cancelled) _booking = null;
      _busy = false;
    });
    messenger?.showSnackBar(
      SnackBar(
        content: Text(cancelled ? s.slotCancelledSnack : s.slotCancelFailed),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = AppStrings.maybeOf(context);
    final booking = _booking;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      child: Column(
        children: [
          const HkIcon(HkIcons.consult, size: 160),
          const SizedBox(height: 24),
          Text(
            s.trainingCallTitle,
            textAlign: TextAlign.center,
            style: HkText.title.copyWith(
              fontSize: 24,
              fontWeight: FontWeight.w600,
              color: ColorPalette.primary,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 12),
          Text.rich(
            TextSpan(
              text: '${s.trainingCallBody} ',
              children: [
                TextSpan(
                  text: SupportLauncher.supportCallNumber,
                  recognizer: _dial,
                  style: const TextStyle(
                    color: ColorPalette.primary,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ],
            ),
            textAlign: TextAlign.center,
            style: HkText.body.copyWith(fontSize: 16, height: 1.5),
          ),
          const SizedBox(height: 24),
          if (booking != null)
            TrainingBookingCard(
              booking: booking,
              onCancel: _busy ? null : _cancel,
            )
          else
            HkPrimaryButton(
              key: const ValueKey('training-book'),
              label: s.slotBookButton,
              onPressed: _busy ? null : _book,
            ),
        ],
      ),
    );
  }
}

/// The user's open booking: when, its status, and a cancel button.
class TrainingBookingCard extends StatelessWidget {
  const TrainingBookingCard({
    super.key,
    required this.booking,
    required this.onCancel,
  });

  final TrainingBooking booking;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.maybeOf(context);
    final scheduled = booking.isScheduled;
    final at = booking.scheduledAt;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(HkSpace.cardPadding),
      decoration: BoxDecoration(
        color: ColorPalette.surface,
        borderRadius: BorderRadius.circular(HkRadius.card),
        border: Border.all(color: ColorPalette.gray200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(s.slotYourBooking, style: HkText.stat)),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color:
                      scheduled ? ColorPalette.green100 : ColorPalette.amber100,
                  borderRadius: BorderRadius.circular(HkRadius.pill),
                ),
                child: Text(
                  scheduled ? s.slotStatusScheduled : s.slotStatusPending,
                  style: HkText.body.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: scheduled
                        ? ColorPalette.green600
                        : ColorPalette.amber600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (booking.hasSlot)
            Row(
              children: [
                const Icon(
                  Icons.event_outlined,
                  size: 20,
                  color: ColorPalette.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.slotWhen(
                      booking.slotDate!,
                      booking.startMinutes!,
                      booking.endMinutes!,
                    ),
                    style: HkText.body.copyWith(fontSize: 16),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 6),
          if (scheduled && at != null)
            Text(
              s.slotCallAt(
                '${s.dayMonth(at)}, ${s.clockTime(at.hour * 60 + at.minute)}',
              ),
              style: HkText.body.copyWith(color: ColorPalette.green600),
            )
          else if (!scheduled)
            Text(
              s.slotStatusRequested,
              style: HkText.body
                  .copyWith(fontSize: 13, color: ColorPalette.gray600),
            ),
          const SizedBox(height: 12),
          HkOutlinedButton(
            key: const ValueKey('training-cancel'),
            label: s.slotCancelBooking,
            onPressed: onCancel,
            variant: HkButtonVariant.danger,
          ),
        ],
      ),
    );
  }
}
