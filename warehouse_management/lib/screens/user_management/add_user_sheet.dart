import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/app_permission.dart';
import '../../services/billing_access_service.dart';
import '../../services/user_service.dart';
import 'staff_access_form.dart';

/// Opens the "নতুন ইউজার" sheet. Returns true when a staff member was added.
Future<bool> showAddUserSheet(BuildContext context) async {
  final created = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const AddUserSheet(),
  );
  return created == true;
}

class AddUserSheet extends StatefulWidget {
  const AddUserSheet({super.key});

  @override
  State<AddUserSheet> createState() => _AddUserSheetState();
}

class _AddUserSheetState extends State<AddUserSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _userService = UserService();

  StaffRole _role = StaffRole.manager;
  Set<AppPermission> _granted = StaffRole.manager.defaultPermissions;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _selectRole(StaffRole role) {
    setState(() {
      _role = role;
      _granted = role.defaultPermissions;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);

    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final permissions = permissionsToMap(_granted);

    try {
      final login = await _userService.provisionStaffLogin(
        name: name,
        phone: phone,
        staffRole: _role.value,
        permissions: permissions,
      );
      await _userService.createStaff(
        authUserId: login.userId,
        name: name,
        phone: '88$phone',
        staffRole: _role.value,
        permissions: permissions,
      );
      if (!mounted) return;
      await _showPinDialog(name: name, phone: phone, pin: login.pin);
      if (mounted) Navigator.of(context).pop(true);
    } on StaffAccountException catch (e) {
      _showError(e.message);
    } on BillingAccessException catch (e) {
      _showError(e.message);
    } catch (e) {
      _showError('ইউজার তৈরি করা যায়নি, আবার চেষ্টা করুন');
    } finally {
      if (mounted) setState(() => _saving = false);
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

  Future<void> _showPinDialog({
    required String name,
    required String phone,
    required String pin,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('ইউজার যুক্ত হয়েছে', style: userTitle(18)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$name এই নম্বর ও পিন দিয়ে লগইন করবেন। পিনটি এখনই তাকে জানিয়ে দিন, এটি আর দেখানো হবে না।',
              style: userText(14, color: UserUiColors.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            Text('মোবাইল: +88$phone', style: userText(14)),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: UserUiColors.managerBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                pin.split('').join('  '),
                textAlign: TextAlign.center,
                style: userTitle(28,
                    weight: FontWeight.w700, color: UserUiColors.managerFg),
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(
                  text: 'হালখাতা লগইন\nমোবাইল: +88$phone\nপিন: $pin'));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                    content: Text('কপি হয়েছে',
                        style: userText(14, color: Colors.white))),
              );
            },
            icon: const Icon(Icons.copy, size: 18),
            label: Text('কপি', style: userText(14, weight: FontWeight.w600)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: UserUiColors.primary),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text('ঠিক আছে',
                style: userText(14,
                    weight: FontWeight.w600, color: Colors.white)),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: userText(14, color: UserUiColors.onSurfaceVariant),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: UserUiColors.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: UserUiColors.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: UserUiColors.primary),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return UserSheetFrame(
      title: 'নতুন ইউজার',
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const UserFieldLabel('নাম'),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              style: userText(14),
              decoration: _inputDecoration('ইউজারের নাম লিখুন'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'নাম লিখুন' : null,
            ),
            const SizedBox(height: 16),
            const UserFieldLabel('মোবাইল নম্বর'),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              style: userText(14),
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(11),
              ],
              decoration: _inputDecoration('01XXXXXXXXX').copyWith(
                prefixIcon: Container(
                  margin: const EdgeInsets.only(right: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: const BoxDecoration(
                    color: UserUiColors.surface,
                    border: Border(
                        right: BorderSide(color: UserUiColors.outline)),
                    borderRadius:
                        BorderRadius.horizontal(left: Radius.circular(8)),
                  ),
                  alignment: Alignment.center,
                  width: 52,
                  child: Text('+88',
                      style: userText(14,
                          weight: FontWeight.w600,
                          color: UserUiColors.onSurfaceVariant)),
                ),
                prefixIconConstraints:
                    const BoxConstraints(minWidth: 0, minHeight: 44),
              ),
              validator: (v) {
                final value = v?.trim() ?? '';
                if (!RegExp(r'^01\d{9}$').hasMatch(value)) {
                  return 'সঠিক ১১ সংখ্যার মোবাইল নম্বর দিন (01XXXXXXXXX)';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            const UserFieldLabel('রোল'),
            StaffRoleChips(selected: _role, onSelected: _selectRole),
            const SizedBox(height: 20),
            const UserFieldLabel('পারমিশন সমূহ'),
            PermissionToggleList(
              granted: _granted,
              onChanged: (permission, value) => setState(() {
                _granted = {..._granted};
                value ? _granted.add(permission) : _granted.remove(permission);
              }),
            ),
          ],
        ),
      ),
      footer: UserPrimaryButton(
        label: 'ইউজার যুক্ত করুন',
        busy: _saving,
        onPressed: _submit,
      ),
    );
  }
}
