import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/models/app_permission.dart';
import 'package:wavezly/models/user_profile.dart';
import 'package:wavezly/services/permission_service.dart';

UserProfile _profile(Map<String, dynamic> extra) => UserProfile.fromJson({
      'id': 'u1',
      'name': 'Test',
      'created_at': '2026-12-01T00:00:00Z',
      ...extra,
    });

void main() {
  test('staff profile reads staff_role and permissions', () {
    final user = _profile({
      'role': 'STAFF',
      'owner_id': 'o1',
      'staff_role': 'CASHIER',
      'permissions': {'sell': true, 'cashbox': true, 'reports': false},
    });
    expect(user.staffRoleEnum, StaffRole.cashier);
    expect(user.roleBadge, 'CASHIER');
    expect(user.grantedPermissions,
        {AppPermission.sell, AppPermission.cashbox});
    expect(user.toUpdateJson().containsKey('permissions'), isFalse);
  });

  test('owner can do everything, staff only what is granted', () {
    final owner = AccessState.fromProfile(_profile({'role': 'OWNER'}));
    expect(AppPermission.values.every(owner.can), isTrue);

    final staff = AccessState.fromProfile(_profile({
      'role': 'STAFF',
      'owner_id': 'o1',
      'permissions': {'sell': true},
    }));
    expect(staff.can(AppPermission.sell), isTrue);
    expect(staff.can(AppPermission.settings), isFalse);
  });

  test('inactive staff gets nothing', () {
    final staff = AccessState.fromProfile(_profile({
      'role': 'STAFF',
      'owner_id': 'o1',
      'is_active': false,
      'permissions': {'sell': true},
    }));
    expect(staff.can(AppPermission.sell), isFalse);
  });

  test('access state survives the cache round trip', () {
    const state = AccessState(
        isOwner: false, isActive: true, granted: {AppPermission.stock});
    final restored = AccessState.fromJson(state.toJson());
    expect(restored.isOwner, isFalse);
    expect(restored.granted, {AppPermission.stock});
  });

  test('role defaults', () {
    expect(StaffRole.manager.defaultPermissions,
        isNot(contains(AppPermission.settings)));
    expect(StaffRole.salesman.defaultPermissions,
        {AppPermission.sell, AppPermission.dueBook, AppPermission.stock});
  });
}
