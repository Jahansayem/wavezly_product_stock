import 'package:flutter/material.dart';

import '../../models/app_permission.dart';
import '../../models/user_profile.dart';
import '../../services/billing_access_service.dart';
import '../../services/user_service.dart';
import 'staff_access_form.dart';

/// Opens the detail sheet for [user]. Returns true when something changed
/// (saved or deleted), so the list reloads.
Future<bool> showUserDetailSheet(BuildContext context, UserProfile user) async {
  final changed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => UserDetailSheet(user: user),
  );
  return changed == true;
}

/// Display form of a stored phone (8801… → +8801…).
String formatUserPhone(String? phone) {
  final value = phone?.trim() ?? '';
  if (value.isEmpty) return '—';
  if (value.startsWith('+')) return value;
  if (value.startsWith('88')) return '+$value';
  if (value.startsWith('01')) return '+88$value';
  return value;
}

class UserDetailSheet extends StatefulWidget {
  const UserDetailSheet({super.key, required this.user});

  final UserProfile user;

  @override
  State<UserDetailSheet> createState() => _UserDetailSheetState();
}

class _UserDetailSheetState extends State<UserDetailSheet> {
  final _userService = UserService();

  late bool _isActive = widget.user.isActive;
  late StaffRole? _role = widget.user.staffRoleEnum;
  late Set<AppPermission> _granted = widget.user.grantedPermissions;
  bool _saving = false;
  bool _deleting = false;

  bool get _readOnly => widget.user.isOwner;
  bool get _busy => _saving || _deleting;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await _userService.updateStaffAccess(
        widget.user.id,
        staffRole: _role?.value,
        permissions: permissionsToMap(_granted),
        isActive: _isActive,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on BillingAccessException catch (e) {
      _showError(e.message);
    } catch (e) {
      _showError('সংরক্ষণ করা যায়নি, আবার চেষ্টা করুন');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text('ইউজার মুছবেন?', style: userTitle(18)),
        content: Text(
          '${widget.user.name} আর লগইন করতে পারবেন না। এটি ফিরিয়ে আনা যাবে না।',
          style: userText(14, color: UserUiColors.onSurfaceVariant),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('বাতিল', style: userText(14, weight: FontWeight.w600)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: UserUiColors.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('মুছুন',
                style: userText(14,
                    weight: FontWeight.w600, color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _deleting = true);
    try {
      await _userService.deleteUser(widget.user.id);
      if (mounted) Navigator.of(context).pop(true);
    } on BillingAccessException catch (e) {
      _showError(e.message);
    } catch (e) {
      _showError('ইউজার মুছা যায়নি, আবার চেষ্টা করুন');
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: userText(14, color: Colors.white)),
        backgroundColor: UserUiColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    return UserSheetFrame(
      title: _readOnly ? 'মালিকের তথ্য' : 'ইউজারের তথ্য',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(user),
          const SizedBox(height: 16),
          if (_readOnly)
            Text(
              'মালিকের সব ফিচারে অনুমতি আছে। মালিকের রোল বা পারমিশন পরিবর্তন করা যায় না।',
              style: userText(14, color: UserUiColors.onSurfaceVariant),
            )
          else ...[
            _activeRow(),
            const SizedBox(height: 16),
            const UserFieldLabel('রোল'),
            StaffRoleChips(
              selected: _role,
              enabled: !_busy,
              onSelected: (role) => setState(() {
                _role = role;
                _granted = role.defaultPermissions;
              }),
            ),
            const SizedBox(height: 20),
            const UserFieldLabel('পারমিশন সমূহ'),
            PermissionToggleList(
              granted: _granted,
              enabled: !_busy,
              onChanged: (permission, value) => setState(() {
                _granted = {..._granted};
                value ? _granted.add(permission) : _granted.remove(permission);
              }),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _delete,
                style: OutlinedButton.styleFrom(
                  foregroundColor: UserUiColors.error,
                  side: const BorderSide(color: UserUiColors.error),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                icon: _deleting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: UserUiColors.error),
                      )
                    : const Icon(Icons.delete_outline, size: 20),
                label: Text('ইউজার মুছুন',
                    style: userText(14,
                        weight: FontWeight.w600, color: UserUiColors.error)),
              ),
            ),
          ],
        ],
      ),
      footer: _readOnly
          ? UserPrimaryButton(
              label: 'বন্ধ করুন',
              onPressed: () => Navigator.of(context).pop(false))
          : UserPrimaryButton(
              label: 'সংরক্ষণ',
              busy: _saving,
              onPressed: _deleting ? null : _save,
            ),
    );
  }

  Widget _header(UserProfile user) {
    return Row(
      children: [
        UserAvatar(user: user, size: 52),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(user.name.isEmpty ? 'নাম নেই' : user.name,
                  style: userText(16, weight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 4),
              Text(formatUserPhone(user.phone),
                  style: userText(12, color: UserUiColors.onSurfaceVariant)),
            ],
          ),
        ),
        RoleBadge(user: user),
      ],
    );
  }

  Widget _activeRow() {
    return Container(
      padding: const EdgeInsets.only(left: 14, right: 6, top: 4, bottom: 4),
      decoration: BoxDecoration(
        color: UserUiColors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('অ্যাকাউন্ট সক্রিয়',
                    style: userText(14, weight: FontWeight.w600)),
                Text(
                  _isActive
                      ? 'এই ইউজার লগইন করে কাজ করতে পারবেন'
                      : 'এই ইউজার পরের বার অ্যাপ খুললে লগআউট হবেন',
                  style: userText(12, color: UserUiColors.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Switch(
            value: _isActive,
            onChanged: _busy ? null : (v) => setState(() => _isActive = v),
            activeThumbColor: Colors.white,
            activeTrackColor: UserUiColors.activeFg,
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: const Color(0xFFE1E2E4),
            trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
          ),
        ],
      ),
    );
  }
}

/// Round initial avatar, colored by role as in the design.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.user, this.size = 44});

  final UserProfile user;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = roleColors(user);
    final initial =
        user.name.trim().isEmpty ? '?' : user.name.trim().characters.first;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: colors.$1, shape: BoxShape.circle),
      child: Text(initial,
          style: userText(size * 0.36,
              weight: FontWeight.w600, color: colors.$2)),
    );
  }
}

class RoleBadge extends StatelessWidget {
  const RoleBadge({super.key, required this.user});

  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    final colors = roleColors(user);
    return UserPill(user.roleBadge,
        background: colors.$1, foreground: colors.$2);
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.isActive});

  final bool isActive;

  @override
  Widget build(BuildContext context) => isActive
      ? const UserPill('Active',
          background: UserUiColors.activeBg, foreground: UserUiColors.activeFg)
      : const UserPill('Inactive',
          background: UserUiColors.muted,
          foreground: UserUiColors.onSurfaceVariant);
}

/// (background, foreground) for a user's avatar and role badge.
(Color, Color) roleColors(UserProfile user) {
  if (user.isOwner) return (UserUiColors.ownerBg, UserUiColors.ownerFg);
  switch (user.staffRoleEnum) {
    case StaffRole.manager:
      return (UserUiColors.managerBg, UserUiColors.managerFg);
    case StaffRole.cashier:
      return (UserUiColors.cashierBg, UserUiColors.cashierFg);
    case StaffRole.salesman:
    case null:
      return (UserUiColors.muted, UserUiColors.onSurfaceVariant);
  }
}
