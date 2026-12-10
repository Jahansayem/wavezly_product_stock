import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/app_permission.dart';
import '../services/permission_service.dart';
import '../utils/color_palette.dart';

/// Shows [child] when the signed-in account has [permission] (or, with
/// [ownerOnly], is the owner); otherwise a "no permission" screen.
class PermissionGate extends StatelessWidget {
  const PermissionGate({
    super.key,
    this.permission,
    this.ownerOnly = false,
    required this.child,
    this.showBackButton = true,
  });

  final AppPermission? permission;
  final bool ownerOnly;
  final Widget child;
  final bool showBackButton;

  static bool allows({AppPermission? permission, bool ownerOnly = false}) {
    final service = PermissionService.instance;
    if (ownerOnly) return service.isOwner;
    return permission == null || service.can(permission);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AccessState>(
      valueListenable: PermissionService.instance.accessNotifier,
      builder: (context, _, __) {
        if (allows(permission: permission, ownerOnly: ownerOnly)) return child;
        return NoPermissionView(showBackButton: showBackButton);
      },
    );
  }
}

class NoPermissionView extends StatelessWidget {
  const NoPermissionView({super.key, this.showBackButton = true});

  final bool showBackButton;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorPalette.gray100,
      appBar: showBackButton
          ? AppBar(
              backgroundColor: Colors.white,
              elevation: 0,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back, color: ColorPalette.gray900),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            )
          : null,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline,
                  size: 56, color: ColorPalette.gray500),
              const SizedBox(height: 16),
              Text(
                'এই ফিচারে আপনার অনুমতি নেই',
                textAlign: TextAlign.center,
                style: GoogleFonts.notoSansBengali(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: ColorPalette.gray900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'অনুমতির জন্য দোকানের মালিকের সাথে যোগাযোগ করুন',
                textAlign: TextAlign.center,
                style: GoogleFonts.notoSansBengali(
                  fontSize: 14,
                  color: ColorPalette.gray600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
