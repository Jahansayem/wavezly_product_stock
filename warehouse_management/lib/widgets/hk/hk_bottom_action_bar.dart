import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/utils/color_palette.dart';

/// Sticky bottom container for 1–2 buttons (usually [HkPrimaryButton]s):
/// white, 8dp padding, square top corners, above the system navigation bar.
/// Two children share the width equally with an 8dp gap.
///
/// Use it as `Scaffold.bottomNavigationBar`, or pin it with `Positioned`.
class HkBottomActionBar extends StatelessWidget {
  const HkBottomActionBar({super.key, required this.children})
      : assert(children.length >= 1 && children.length <= 2);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ColorPalette.surface,
      elevation: 8,
      shadowColor: const Color(0x33000000),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(HkSpace.gap),
          child: Row(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(width: HkSpace.gap),
                Expanded(child: children[i]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
