import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/services/training_booking_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/support_launcher.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/widgets/hk/hk_icon.dart';

/// প্রশিক্ষণ কল: illustration, title, the support number (tap to dial) and
/// "ট্রেনিং বুক করুন", which asks first and then sends one booking request.
/// While the user has an open booking the button stays grey and disabled.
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

  bool _booked = false;
  bool _busy = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _service.hasOpenBooking().then((open) {
      if (mounted) {
        setState(() {
          _booked = open;
          _busy = false;
        });
      }
    });
  }

  @override
  void dispose() {
    _dial.dispose();
    super.dispose();
  }

  Future<void> _book() async {
    final s = AppStrings.maybeOf(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _busy = true);
    final phone = await _service.userPhone();
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.trainingBookConfirmTitle, style: HkText.title),
        content: Text(s.trainingBookConfirmBody(phone), style: HkText.body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.trainingBookCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.trainingBookConfirm),
          ),
        ],
      ),
    );
    if (ok != true) {
      if (mounted) setState(() => _busy = false);
      return;
    }
    final outcome = await _service.book(phone: phone);
    if (!mounted) return;
    final booked = outcome == TrainingBookingOutcome.booked ||
        outcome == TrainingBookingOutcome.alreadyBooked;
    setState(() {
      _booked = booked;
      _busy = false;
    });
    messenger?.showSnackBar(
      SnackBar(
        content: Text(switch (outcome) {
          TrainingBookingOutcome.booked ||
          TrainingBookingOutcome.alreadyBooked =>
            s.trainingBookedSnack,
          TrainingBookingOutcome.offline => s.trainingBookOffline,
          TrainingBookingOutcome.failed => s.trainingBookFailed,
        },),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = AppStrings.maybeOf(context);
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
          HkPrimaryButton(
            label: _booked ? s.trainingBookedButton : s.trainingBookButton,
            onPressed: _booked || _busy ? null : _book,
          ),
        ],
      ),
    );
  }
}
