import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/services/feedback_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/hk/hk.dart';

enum _Stage { choose, form, thanks }

/// "মতামত দিন": ভালো opens the Play Store review flow, খারাপ asks for a short
/// message saved to `app_feedback`. [show] returns true once the user picked
/// either option, false when the sheet was closed without a choice.
class RatingSheet extends StatefulWidget {
  const RatingSheet({
    super.key,
    required this.onRated,
    this.feedbackService = const FeedbackService(),
  });

  /// Called as soon as ভালো or খারাপ is tapped.
  final Future<void> Function() onRated;
  final FeedbackService feedbackService;

  static Future<bool> show(
    BuildContext context, {
    required Future<void> Function() onRated,
  }) async {
    var rated = false;
    final good = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ColorPalette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => RatingSheet(
        onRated: () async {
          rated = true;
          await onRated();
        },
      ),
    );
    if (good == true) await _openStoreReview();
    return rated;
  }

  static Future<void> _openStoreReview() async {
    try {
      final review = InAppReview.instance;
      if (await review.isAvailable()) {
        await review.requestReview();
      } else {
        await review.openStoreListing();
      }
    } catch (e) {
      debugPrint('RatingSheet: review flow failed: $e');
    }
  }

  @override
  State<RatingSheet> createState() => _RatingSheetState();
}

class _RatingSheetState extends State<RatingSheet> {
  _Stage _stage = _Stage.choose;
  final _message = TextEditingController();
  final _phone = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _message.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pickGood() async {
    await widget.onRated();
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _pickBad() async {
    await widget.onRated();
    if (mounted) setState(() => _stage = _Stage.form);
  }

  Future<void> _send() async {
    final s = AppStrings.maybeOf(context);
    if (_message.text.trim().isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    final ok = await widget.feedbackService.submit(
      rating: 'bad',
      message: _message.text,
      phone: _phone.text,
    );
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (ok) {
        _stage = _Stage.thanks;
      } else {
        _error = s.feedbackSendFailed;
      }
    });
    if (ok) {
      await Future<void>.delayed(const Duration(milliseconds: 1600));
      if (mounted) Navigator.of(context).pop(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.maybeOf(context);
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 4, 0),
              child: Row(
                children: [
                  Expanded(child: Text(s.ratingTitle, style: HkText.title)),
                  IconButton(
                    tooltip: s.popupClose,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: switch (_stage) {
                _Stage.choose => _buildChoose(s),
                _Stage.form => _buildForm(s),
                _Stage.thanks => _buildThanks(s),
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChoose(AppStrings s) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          s.ratingQuestion,
          textAlign: TextAlign.center,
          style: HkText.stat,
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _RoundOption(
              emoji: '😞',
              label: s.ratingBad,
              color: ColorPalette.danger,
              onTap: _pickBad,
            ),
            _RoundOption(
              emoji: '😊',
              label: s.ratingGood,
              color: ColorPalette.success,
              onTap: _pickGood,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildForm(AppStrings s) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(HkRadius.card),
      borderSide: const BorderSide(color: ColorPalette.gray300),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s.feedbackPrompt, style: HkText.body),
        const SizedBox(height: 12),
        TextField(
          controller: _message,
          autofocus: true,
          minLines: 3,
          maxLines: 5,
          maxLength: 2000,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: s.feedbackMessageHint,
            border: border,
            enabledBorder: border,
            counterText: '',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[0-9+]')),
            LengthLimitingTextInputFormatter(20),
          ],
          decoration: InputDecoration(
            hintText: s.feedbackPhoneHint,
            border: border,
            enabledBorder: border,
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            style: HkText.body.copyWith(color: ColorPalette.danger),
          ),
        ],
        const SizedBox(height: 16),
        HkPrimaryButton(
          label: s.feedbackSend,
          onPressed: _sending || _message.text.trim().isEmpty ? null : _send,
        ),
      ],
    );
  }

  Widget _buildThanks(AppStrings s) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.check_circle, size: 64, color: ColorPalette.success),
        const SizedBox(height: 12),
        Text(s.feedbackThanks, style: HkText.title),
        const SizedBox(height: 4),
        Text(s.feedbackThanksBody, style: HkText.body),
      ],
    );
  }
}

class _RoundOption extends StatelessWidget {
  const _RoundOption({
    required this.emoji,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String emoji;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: 0.12),
                border: Border.all(color: color, width: 2),
              ),
              alignment: Alignment.center,
              child: Text(emoji, style: const TextStyle(fontSize: 44)),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: HkText.stat.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
