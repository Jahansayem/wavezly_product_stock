/// Features an owner can grant to a staff member.
/// `key` is what is stored in profiles.permissions (jsonb).
enum AppPermission {
  sell('sell', 'বেচা'),
  purchase('purchase', 'কেনা'),
  dueBook('due_book', 'বাকির খাতা'),
  expense('expense', 'খরচ'),
  stock('stock', 'স্টক'),
  reports('reports', 'রিপোর্ট দেখা'),
  cashbox('cashbox', 'ক্যাশবক্স'),
  settings('settings', 'সেটিংস');

  const AppPermission(this.key, this.label);

  final String key;
  final String label;
}

/// Shop-level job titles for STAFF profiles (profiles.staff_role).
enum StaffRole {
  manager('MANAGER', 'ম্যানেজার'),
  salesman('SALESMAN', 'সেলসম্যান'),
  cashier('CASHIER', 'ক্যাশিয়ার');

  const StaffRole(this.value, this.label);

  final String value;
  final String label;

  static StaffRole? fromValue(String? value) {
    if (value == null) return null;
    for (final role in StaffRole.values) {
      if (role.value == value.toUpperCase()) return role;
    }
    return null;
  }

  /// Toggles pre-filled when the owner picks this role.
  Set<AppPermission> get defaultPermissions {
    switch (this) {
      case StaffRole.manager:
        return AppPermission.values
            .where((p) => p != AppPermission.settings)
            .toSet();
      case StaffRole.salesman:
        return {AppPermission.sell, AppPermission.dueBook, AppPermission.stock};
      case StaffRole.cashier:
        return {
          AppPermission.sell,
          AppPermission.cashbox,
          AppPermission.dueBook,
        };
    }
  }
}

/// Turns a set of granted permissions into the jsonb map stored in profiles.
Map<String, bool> permissionsToMap(Set<AppPermission> granted) => {
      for (final p in AppPermission.values) p.key: granted.contains(p),
    };

/// Reads the jsonb map from profiles into a set of granted permissions.
Set<AppPermission> permissionsFromMap(Map<String, bool> map) =>
    AppPermission.values.where((p) => map[p.key] == true).toSet();
