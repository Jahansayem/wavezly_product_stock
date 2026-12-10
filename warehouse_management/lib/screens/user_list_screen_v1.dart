import 'dart:async';

import 'package:flutter/material.dart';

import '../models/app_permission.dart';
import '../models/user_profile.dart';
import '../services/user_service.dart';
import '../utils/number_formatter.dart';
import 'user_management/add_user_sheet.dart';
import 'user_management/staff_access_form.dart';
import 'user_management/user_detail_sheet.dart';

/// UserListScreenV1 ("অ্যাপ অ্যাক্সেস")
/// The owner's staff list: search, filter, sort, add staff with a role and
/// permissions, and open a staff member to edit or remove them.
/// Design: Stitch "ইউজার লিস্ট (User List)".
class UserListScreenV1 extends StatefulWidget {
  const UserListScreenV1({Key? key}) : super(key: key);

  @override
  State<UserListScreenV1> createState() => _UserListScreenV1State();
}

enum _UserFilter {
  all('সব'),
  manager('ম্যানেজার'),
  salesman('সেলসম্যান'),
  cashier('ক্যাশিয়ার'),
  active('সক্রিয়'),
  inactive('নিষ্ক্রিয়');

  const _UserFilter(this.label);
  final String label;

  bool matches(UserProfile user) {
    switch (this) {
      case _UserFilter.all:
        return true;
      case _UserFilter.manager:
        return user.staffRoleEnum == StaffRole.manager;
      case _UserFilter.salesman:
        return user.staffRoleEnum == StaffRole.salesman;
      case _UserFilter.cashier:
        return user.staffRoleEnum == StaffRole.cashier;
      case _UserFilter.active:
        return user.isActive;
      case _UserFilter.inactive:
        return !user.isActive;
    }
  }
}

enum _UserSort {
  newest('নতুন থেকে পুরাতন'),
  oldest('পুরাতন থেকে নতুন'),
  name('নাম অনুযায়ী');

  const _UserSort(this.label);
  final String label;
}

class _UserListScreenV1State extends State<UserListScreenV1> {
  final UserService _userService = UserService();
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounceTimer;

  List<UserProfile> _allUsers = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _searchQuery = '';
  _UserFilter _filter = _UserFilter.all;
  _UserSort _sort = _UserSort.oldest;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final users = await _userService.getUsers();
      if (!mounted) return;
      setState(() {
        _allUsers = users;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'ডেটা লোড করতে ব্যর্থ হয়েছে';
        _isLoading = false;
      });
    }
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _searchQuery = query.trim().toLowerCase());
    });
  }

  /// Owner first, then the staff filtered, searched and sorted.
  List<UserProfile> get _visibleUsers {
    final query = _searchQuery;
    final users = _allUsers.where((user) {
      if (!_filter.matches(user)) return false;
      if (query.isEmpty) return true;
      return user.name.toLowerCase().contains(query) ||
          (user.phone ?? '').toLowerCase().contains(query) ||
          user.roleBadge.toLowerCase().contains(query) ||
          user.roleLabel.contains(query);
    }).toList();

    users.sort((a, b) {
      if (a.isOwner != b.isOwner) return a.isOwner ? -1 : 1;
      switch (_sort) {
        case _UserSort.newest:
          return b.createdAt.compareTo(a.createdAt);
        case _UserSort.oldest:
          return a.createdAt.compareTo(b.createdAt);
        case _UserSort.name:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      }
    });
    return users;
  }

  Future<void> _openFilterSheet() async {
    final selected = await showModalBottomSheet<_UserFilter>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ফিল্টার', style: userTitle(18)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final f in _UserFilter.values)
                    ChoiceChip(
                      label: Text(f.label,
                          style: userText(12,
                              weight: FontWeight.w600,
                              color: f == _filter
                                  ? Colors.white
                                  : UserUiColors.onSurfaceVariant)),
                      selected: f == _filter,
                      showCheckmark: false,
                      selectedColor: UserUiColors.primary,
                      backgroundColor: Colors.white,
                      shape: StadiumBorder(
                        side: BorderSide(
                            color: f == _filter
                                ? UserUiColors.primary
                                : UserUiColors.outline),
                      ),
                      onSelected: (_) => Navigator.of(sheetContext).pop(f),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (selected != null && mounted) setState(() => _filter = selected);
  }

  Future<void> _openAddUser() async {
    if (await showAddUserSheet(context)) _loadUsers();
  }

  Future<void> _openUser(UserProfile user) async {
    if (await showUserDetailSheet(context, user)) _loadUsers();
  }

  void _showHelp() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text('অ্যাপ অ্যাক্সেস', style: userTitle(18)),
        content: Text(
          'দোকানের কর্মীদের জন্য আলাদা লগইন তৈরি করুন। প্রত্যেক ইউজার শুধু সেই ফিচারগুলো দেখতে পাবেন যেগুলোর পারমিশন আপনি চালু করবেন। ইউজার যুক্ত করার পর দেখানো পিন দিয়ে তিনি নিজের মোবাইল নম্বরে লগইন করবেন।',
          style: userText(14, color: UserUiColors.onSurfaceVariant),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text('ঠিক আছে', style: userText(14, weight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: UserUiColors.surface,
      appBar: AppBar(
        backgroundColor: UserUiColors.appBar,
        surfaceTintColor: Colors.transparent,
        elevation: 1,
        shadowColor: Colors.black26,
        titleSpacing: 0,
        leading: IconButton(
          tooltip: 'ফিরে যান',
          icon: const Icon(Icons.arrow_back, color: UserUiColors.onSurface),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text('ইউজার লিস্ট', style: userTitle(18, weight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'সাহায্য',
            icon: const Icon(Icons.help_outline, color: UserUiColors.onSurface),
            onPressed: _showHelp,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadUsers,
        color: UserUiColors.primary,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            _buildSearchRow(),
            if (_filter != _UserFilter.all) ...[
              const SizedBox(height: 10),
              _buildActiveFilter(),
            ],
            const SizedBox(height: 16),
            _buildSummaryRow(),
            const SizedBox(height: 12),
            ..._buildListContent(),
          ],
        ),
      ),
      bottomNavigationBar: _buildAddButton(),
    );
  }

  Widget _buildSearchRow() {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide:
          BorderSide(color: UserUiColors.outline.withValues(alpha: 0.6)),
    );
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            style: userText(14),
            decoration: InputDecoration(
              hintText: 'ইউজার খুঁজুন',
              hintStyle: userText(14, color: UserUiColors.onSurfaceVariant),
              prefixIcon: const Icon(Icons.search,
                  color: UserUiColors.onSurfaceVariant, size: 22),
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: border,
              enabledBorder: border,
              focusedBorder: border.copyWith(
                  borderSide: const BorderSide(color: UserUiColors.primary)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Material(
          color: _filter == _UserFilter.all
              ? Colors.white
              : UserUiColors.managerBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: UserUiColors.outline.withValues(alpha: 0.6)),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: _openFilterSheet,
            child: SizedBox(
              width: 46,
              height: 46,
              child: Icon(Icons.tune,
                  semanticLabel: 'ফিল্টার',
                  color: _filter == _UserFilter.all
                      ? UserUiColors.onSurfaceVariant
                      : UserUiColors.managerFg),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActiveFilter() {
    return Align(
      alignment: Alignment.centerLeft,
      child: InputChip(
        label: Text('ফিল্টার: ${_filter.label}',
            style: userText(12,
                weight: FontWeight.w600, color: UserUiColors.managerFg)),
        backgroundColor: UserUiColors.managerBg,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        deleteIconColor: UserUiColors.managerFg,
        onDeleted: () => setState(() => _filter = _UserFilter.all),
      ),
    );
  }

  Widget _buildSummaryRow() {
    final count = _isLoading ? null : _visibleUsers.length;
    return Row(
      children: [
        Expanded(
          child: Text(
            count == null
                ? 'ব্যবহারকারীর সংখ্যাঃ …'
                : 'ব্যবহারকারীর সংখ্যাঃ ${NumberFormatter.formatIntToBengali(count)}',
            style: userText(12,
                weight: FontWeight.w600, color: UserUiColors.onSurfaceVariant),
          ),
        ),
        PopupMenuButton<_UserSort>(
          initialValue: _sort,
          color: Colors.white,
          onSelected: (sort) => setState(() => _sort = sort),
          itemBuilder: (_) => [
            for (final s in _UserSort.values)
              PopupMenuItem(
                value: s,
                child: Text(s.label,
                    style: userText(14,
                        weight: s == _sort ? FontWeight.w600 : FontWeight.w400,
                        color: s == _sort
                            ? UserUiColors.primary
                            : UserUiColors.onSurface)),
              ),
          ],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                  color: UserUiColors.outline.withValues(alpha: 0.6)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Sort by: ${_sort.label}', style: userText(12)),
                const SizedBox(width: 2),
                const Icon(Icons.expand_more,
                    size: 18, color: UserUiColors.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildListContent() {
    if (_isLoading) {
      return const [
        Padding(
          padding: EdgeInsets.only(top: 64),
          child: Center(
              child: CircularProgressIndicator(color: UserUiColors.primary)),
        ),
      ];
    }
    if (_errorMessage != null) {
      return [
        _buildMessage(
          icon: Icons.cloud_off,
          text: _errorMessage!,
          action: TextButton(
            onPressed: _loadUsers,
            child: Text('আবার চেষ্টা করুন',
                style: userText(14,
                    weight: FontWeight.w600, color: UserUiColors.primary)),
          ),
        ),
      ];
    }
    final users = _visibleUsers;
    if (users.isEmpty) {
      final hasStaff = _allUsers.any((u) => u.isStaff);
      return [
        _buildMessage(
          icon: Icons.group_outlined,
          text: (_searchQuery.isNotEmpty || _filter != _UserFilter.all)
              ? 'কোনো ইউজার পাওয়া যায়নি'
              : hasStaff
                  ? 'কোনো ইউজার নেই'
                  : 'এখনো কোনো ইউজার যুক্ত করা হয়নি',
        ),
      ];
    }
    return [
      for (final user in users) ...[
        _UserCard(user: user, onTap: () => _openUser(user)),
        const SizedBox(height: 12),
      ],
    ];
  }

  Widget _buildMessage(
      {required IconData icon, required String text, Widget? action}) {
    return Padding(
      padding: const EdgeInsets.only(top: 56),
      child: Column(
        children: [
          Icon(icon, size: 48, color: UserUiColors.outline),
          const SizedBox(height: 12),
          Text(text,
              textAlign: TextAlign.center,
              style: userText(14, color: UserUiColors.onSurfaceVariant)),
          if (action != null) ...[const SizedBox(height: 8), action],
        ],
      ),
    );
  }

  Widget _buildAddButton() {
    return Container(
      color: UserUiColors.surface.withValues(alpha: 0.95),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: UserPrimaryButton(
            label: '+ নতুন ইউজার যুক্ত করুন',
            onPressed: _openAddUser,
          ),
        ),
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({required this.user, required this.onTap});

  final UserProfile user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: UserUiColors.outline.withValues(alpha: 0.5)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              UserAvatar(user: user),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(user.name.isEmpty ? 'নাম নেই' : user.name,
                            style: userText(16, weight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis),
                        RoleBadge(user: user),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Flexible(
                          child: Text(formatUserPhone(user.phone),
                              overflow: TextOverflow.ellipsis,
                              style: userText(12,
                                  color: UserUiColors.onSurfaceVariant)),
                        ),
                        const SizedBox(width: 8),
                        StatusPill(isActive: user.isActive),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right,
                  color: UserUiColors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
