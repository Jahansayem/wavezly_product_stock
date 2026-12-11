import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/widgets/hk/hk_icon.dart';

/// Explains why Halkhata wants notifications before the system dialog.
/// Pops true for "অনুমতি দিন", false for "পরে" / dismiss.
class NotificationPermissionSheet extends StatelessWidget {
  const NotificationPermissionSheet({super.key});

  static Future<bool> show(BuildContext context) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: ColorPalette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const NotificationPermissionSheet(),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.maybeOf(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: ColorPalette.gray300,
                  borderRadius: BorderRadius.circular(HkRadius.pill),
                ),
              ),
            ),
            const SizedBox(height: 20),
            // Illustration slot: replace with a Halkhata illustration asset
            // when one exists; the bell icon stands in until then.
            Center(
              child: Container(
                width: 120,
                height: 120,
                decoration: const BoxDecoration(
                  color: ColorPalette.slate100,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const HkIcon(
                  HkIcons.bell,
                  size: 64,
                  color: ColorPalette.primary,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              s.popupNotifTitle,
              textAlign: TextAlign.center,
              style: HkText.title,
            ),
            const SizedBox(height: 12),
            _Reason(
                icon: Icons.inventory_2_outlined,
                text: s.popupNotifReasonStock),
            const SizedBox(height: 8),
            _Reason(
                icon: Icons.event_note_outlined, text: s.popupNotifReasonDue),
            const SizedBox(height: 24),
            HkPrimaryButton(
              label: s.popupNotifAllow,
              onPressed: () => Navigator.of(context).pop(true),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: HkSize.minTap,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                style: TextButton.styleFrom(
                  foregroundColor: ColorPalette.gray600,
                  textStyle: HkText.button.copyWith(fontSize: 16),
                ),
                child: Text(s.popupNotifLater),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Reason extends StatelessWidget {
  const _Reason({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: ColorPalette.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: HkText.body.copyWith(color: ColorPalette.gray600),
          ),
        ),
      ],
    );
  }
}
