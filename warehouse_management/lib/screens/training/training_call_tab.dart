import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/support_launcher.dart';
import 'package:wavezly/widgets/hk/hk_icon.dart';

/// প্রশিক্ষণ কল tab: illustration, title, the support number (tap to dial).
class TrainingCallTab extends StatefulWidget {
  const TrainingCallTab({super.key});

  @override
  State<TrainingCallTab> createState() => _TrainingCallTabState();
}

class _TrainingCallTabState extends State<TrainingCallTab> {
  late final TapGestureRecognizer _dial = TapGestureRecognizer()
    ..onTap = () => SupportLauncher.callSupport(context);

  @override
  void dispose() {
    _dial.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
        ],
      ),
    );
  }
}
