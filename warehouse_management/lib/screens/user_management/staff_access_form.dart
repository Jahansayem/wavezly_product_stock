import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/utils/color_palette.dart';

import '../../models/app_permission.dart';

/// Colors from the Stitch "ইউজার লিস্ট" design.
class UserUiColors {
  static const appBar = ColorPalette.appBarStart;
  static const primary = Color(0xFF2563EB);
  static const primaryDark = Color(0xFF004AC6);
  static const surface = Color(0xFFF3F4F6);
  static const card = Colors.white;
  static const outline = Color(0xFFC3C6D7);
  static const divider = Color(0xFFE7E8EA);
  static const onSurface = Color(0xFF191C1E);
  static const onSurfaceVariant = Color(0xFF434655);
  static const muted = Color(0xFFE7E8EA);
  static const activeBg = Color(0xFFDCFCE7);
  static const activeFg = Color(0xFF16A34A);
  static const ownerBg = Color(0xFFFFDF9E);
  static const ownerFg = Color(0xFF5B4300);
  static const managerBg = Color(0xFFDBE1FF);
  static const managerFg = Color(0xFF003EA8);
  static const cashierBg = Color(0xFFFFDBCD);
  static const cashierFg = Color(0xFF7D2D00);
  static const error = Color(0xFFBA1A1A);
}

TextStyle userText(double size,
        {FontWeight weight = FontWeight.w400,
        Color color = UserUiColors.onSurface}) =>
    GoogleFonts.notoSansBengali(
        fontSize: size, fontWeight: weight, color: color);

TextStyle userTitle(double size,
        {FontWeight weight = FontWeight.w600,
        Color color = UserUiColors.onSurface}) =>
    GoogleFonts.hindSiliguri(fontSize: size, fontWeight: weight, color: color);

/// Small rounded label used for role badges and status pills.
class UserPill extends StatelessWidget {
  const UserPill(this.text,
      {super.key, required this.background, required this.foreground});

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(text,
          style: userText(11, weight: FontWeight.w500, color: foreground)),
    );
  }
}

/// Field label above an input, like the design's `label-md`.
class UserFieldLabel extends StatelessWidget {
  const UserFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: userText(12, weight: FontWeight.w600)),
      );
}

/// রোল chips (ম্যানেজার / সেলসম্যান / ক্যাশিয়ার).
class StaffRoleChips extends StatelessWidget {
  const StaffRoleChips({
    super.key,
    required this.selected,
    required this.onSelected,
    this.enabled = true,
  });

  final StaffRole? selected;
  final ValueChanged<StaffRole> onSelected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final role in StaffRole.values)
          _chip(role, role == selected),
      ],
    );
  }

  Widget _chip(StaffRole role, bool isSelected) {
    return Material(
      color: isSelected ? UserUiColors.primary : UserUiColors.card,
      shape: StadiumBorder(
        side: BorderSide(
          color: isSelected ? UserUiColors.primary : UserUiColors.outline,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: enabled ? () => onSelected(role) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Text(
            role.label,
            style: userText(
              12,
              weight: FontWeight.w600,
              color: isSelected ? Colors.white : UserUiColors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

/// পারমিশন সমূহ: one switch per [AppPermission] in a bordered card.
class PermissionToggleList extends StatelessWidget {
  const PermissionToggleList({
    super.key,
    required this.granted,
    required this.onChanged,
    this.enabled = true,
  });

  final Set<AppPermission> granted;
  final void Function(AppPermission permission, bool value) onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final permissions = AppPermission.values;
    return Container(
      decoration: BoxDecoration(
        color: UserUiColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: UserUiColors.outline.withValues(alpha: 0.6)),
      ),
      child: Column(
        children: [
          for (var i = 0; i < permissions.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, thickness: 1, color: UserUiColors.divider),
            _row(permissions[i]),
          ],
        ],
      ),
    );
  }

  Widget _row(AppPermission permission) {
    final value = granted.contains(permission);
    return InkWell(
      onTap: enabled ? () => onChanged(permission, !value) : null,
      child: Padding(
        padding: const EdgeInsets.only(left: 14, right: 6),
        child: Row(
          children: [
            Expanded(child: Text(permission.label, style: userText(14))),
            Switch(
              value: value,
              onChanged: enabled ? (v) => onChanged(permission, v) : null,
              activeThumbColor: Colors.white,
              activeTrackColor: UserUiColors.primary,
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: const Color(0xFFE1E2E4),
              trackOutlineColor:
                  WidgetStateProperty.all(Colors.transparent),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared frame of the add and detail sheets: drag handle, title row with a
/// close button, scrolling body and a footer.
class UserSheetFrame extends StatelessWidget {
  const UserSheetFrame({
    super.key,
    required this.title,
    required this.body,
    required this.footer,
  });

  final String title;
  final Widget body;
  final Widget footer;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: media.size.height * 0.85),
        child: Container(
          decoration: const BoxDecoration(
            color: UserUiColors.card,
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 4),
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: UserUiColors.outline,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                decoration: const BoxDecoration(
                  border:
                      Border(bottom: BorderSide(color: UserUiColors.divider)),
                ),
                child: Row(
                  children: [
                    Expanded(child: Text(title, style: userTitle(18))),
                    IconButton(
                      tooltip: 'বন্ধ করুন',
                      icon: const Icon(Icons.close,
                          color: UserUiColors.onSurfaceVariant),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: body,
                ),
              ),
              Container(
                padding: EdgeInsets.fromLTRB(
                    16, 12, 16, 12 + media.padding.bottom),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: UserUiColors.divider)),
                ),
                child: footer,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-width blue button from the design.
class UserPrimaryButton extends StatelessWidget {
  const UserPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: busy ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: UserUiColors.primary,
          disabledBackgroundColor: UserUiColors.primary.withValues(alpha: 0.6),
          foregroundColor: Colors.white,
          elevation: 2,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: busy
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                    strokeWidth: 2.4, color: Colors.white),
              )
            : Text(label,
                style: userText(14,
                    weight: FontWeight.w600, color: Colors.white)),
      ),
    );
  }
}
