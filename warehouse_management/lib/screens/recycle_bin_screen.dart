import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/services/soft_delete_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/date_formatter.dart';
import 'package:wavezly/utils/number_formatter.dart';

/// রিসাইকেল বিন: deleted records of the last 30 days, by book, with restore
/// and permanent delete.
class RecycleBinScreen extends StatefulWidget {
  const RecycleBinScreen({super.key});

  @override
  State<RecycleBinScreen> createState() => _RecycleBinScreenState();
}

class _BinTab {
  final String label;
  final List<RecycleEntity> entities;
  const _BinTab(this.label, this.entities);
}

const _tabs = [
  _BinTab('বাকির খাতা',
      [RecycleEntity.customer, RecycleEntity.dueTransaction]),
  _BinTab('বিক্রির খাতা', [RecycleEntity.sale]),
  _BinTab('কেনার খাতা', [RecycleEntity.purchase]),
  _BinTab('প্রোডাক্ট লিস্ট', [RecycleEntity.product]),
];

// Same palette as the contacts screen.
const _appBarYellow = ColorPalette.appBarStart;
const _primary = Color(0xFF2563EB);
const _surface = ColorPalette.canvas;
const _card = Colors.white;
const _outline = Color(0xFFC3C6D7);
const _onSurface = Color(0xFF191C1E);
const _onSurfaceVariant = Color(0xFF434655);
const _credit = Color(0xFF16A34A);
const _due = Color(0xFFDC2626);

class _RecycleBinScreenState extends State<RecycleBinScreen>
    with SingleTickerProviderStateMixin {
  final SoftDeleteService _service = SoftDeleteService();
  final TextEditingController _searchController = TextEditingController();
  late final TabController _tabController;

  Map<RecycleEntity, List<RecycleBinItem>> _items = {};
  bool _loading = true;
  String? _error;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Data
  // ---------------------------------------------------------------------------

  Future<void> _load() async {
    try {
      final result = <RecycleEntity, List<RecycleBinItem>>{};
      for (final entity in RecycleEntity.values) {
        result[entity] = await _service.listDeleted(entity);
      }
      if (!mounted) return;
      setState(() {
        _items = result;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  List<RecycleBinItem> _itemsFor(_BinTab tab) {
    final query = _searchController.text.trim().toLowerCase();
    final englishQuery = NumberFormatter.bengaliToEnglish(query);
    final list = [
      for (final e in tab.entities) ...(_items[e] ?? const <RecycleBinItem>[]),
    ].where((item) {
      if (query.isEmpty) return true;
      final haystack = NumberFormatter.bengaliToEnglish(
        '${item.title} ${item.subtitle ?? ''} ${item.amount ?? ''}',
      ).toLowerCase();
      return haystack.contains(query) || haystack.contains(englishQuery);
    }).toList()
      ..sort((a, b) => b.deletedAt.compareTo(a.deletedAt));
    return list;
  }

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  Future<void> _restore(RecycleBinItem item) async {
    setState(() => _busy.add(item.id));
    try {
      await _service.restore(item);
      _toast('ফিরিয়ে আনা হয়েছে');
      await _load();
    } on RestoreBlockedException catch (e) {
      _toast(e.message, error: true);
    } catch (e) {
      _toast('ফিরিয়ে আনা যায়নি: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(item.id));
    }
  }

  Future<void> _deleteForever(RecycleBinItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'স্থায়ীভাবে মুছবেন?',
          style: GoogleFonts.hindSiliguri(fontWeight: FontWeight.w700),
        ),
        content: Text(
          item.entity == RecycleEntity.customer
              ? '"${item.title}" ও তার সব লেনদেন চিরতরে মুছে যাবে। এটি আর ফিরিয়ে আনা যাবে না।'
              : '"${_displayTitle(item)}" চিরতরে মুছে যাবে। এটি আর ফিরিয়ে আনা যাবে না।',
          style: GoogleFonts.notoSansBengali(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('বাতিল', style: GoogleFonts.notoSansBengali()),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'মুছে ফেলুন',
              style: GoogleFonts.notoSansBengali(
                color: _due,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy.add(item.id));
    try {
      await _service.hardDelete(item);
      _toast('স্থায়ীভাবে মুছে ফেলা হয়েছে');
      await _load();
    } catch (e) {
      _toast('মুছে ফেলা যায়নি: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(item.id));
    }
  }

  void _toast(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.notoSansBengali()),
        backgroundColor: error ? _due : _onSurface,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _surface,
      appBar: AppBar(
        backgroundColor: _appBarYellow,
        foregroundColor: _onSurface,
        elevation: 1,
        titleSpacing: 0,
        title: Text(
          'রিসাইকেল বিন',
          style: GoogleFonts.hindSiliguri(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: _onSurface,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: ColoredBox(
            color: _card,
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: _primary,
              unselectedLabelColor: _onSurfaceVariant,
              indicatorColor: _primary,
              indicatorWeight: 2,
              labelStyle: GoogleFonts.notoSansBengali(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
              unselectedLabelStyle: GoogleFonts.notoSansBengali(
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              tabs: [for (final t in _tabs) Tab(text: t.label)],
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: _buildSearchField(),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Icon(Icons.info_outline,
                    size: 16, color: _onSurfaceVariant),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'মুছে ফেলা তথ্য ৩০ দিন পর স্থায়ীভাবে মুছে যাবে',
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 12,
                      color: _onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: _primary));
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'তথ্য লোড করা যায়নি\n$_error',
            textAlign: TextAlign.center,
            style: GoogleFonts.notoSansBengali(color: _due),
          ),
        ),
      );
    }
    return TabBarView(
      controller: _tabController,
      children: [for (final t in _tabs) _buildList(_itemsFor(t))],
    );
  }

  Widget _buildSearchField() {
    return Container(
      decoration: BoxDecoration(
        color: _card,
        border: Border.all(color: _outline),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          const Icon(Icons.search, color: _onSurfaceVariant, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              style: GoogleFonts.notoSansBengali(
                fontSize: 14,
                color: _onSurface,
              ),
              decoration: InputDecoration(
                hintText: 'খোজ করুন',
                hintStyle: GoogleFonts.notoSansBengali(
                  fontSize: 14,
                  color: _onSurfaceVariant,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          if (_searchController.text.isNotEmpty)
            InkWell(
              onTap: () => setState(_searchController.clear),
              child: const Icon(Icons.close,
                  color: _onSurfaceVariant, size: 20),
            ),
        ],
      ),
    );
  }

  Widget _buildList(List<RecycleBinItem> items) {
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          children: [
            const SizedBox(height: 80),
            const Icon(Icons.delete_outline_rounded,
                size: 64, color: _outline),
            const SizedBox(height: 12),
            Text(
              _searchController.text.isEmpty
                  ? 'রিসাইকেল বিন খালি'
                  : 'কিছু পাওয়া যায়নি',
              textAlign: TextAlign.center,
              style: GoogleFonts.notoSansBengali(
                fontSize: 15,
                color: _onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, i) => _buildCard(items[i]),
      ),
    );
  }

  String _displayTitle(RecycleBinItem item) {
    if (item.title.trim().isNotEmpty) return item.title;
    switch (item.entity) {
      case RecycleEntity.sale:
        return 'সাধারণ কাস্টমার';
      case RecycleEntity.purchase:
        return 'সাপ্লায়ার ছাড়া কেনা';
      default:
        return 'নাম নেই';
    }
  }

  ({IconData icon, String kind}) _entityInfo(RecycleEntity entity) {
    switch (entity) {
      case RecycleEntity.customer:
        return (icon: Icons.person_outline, kind: 'কন্টাক্ট');
      case RecycleEntity.dueTransaction:
        return (icon: Icons.receipt_long_outlined, kind: 'লেনদেন');
      case RecycleEntity.sale:
        return (icon: Icons.point_of_sale_outlined, kind: 'বিক্রি');
      case RecycleEntity.purchase:
        return (icon: Icons.shopping_cart_outlined, kind: 'কেনা');
      case RecycleEntity.product:
        return (icon: Icons.inventory_2_outlined, kind: 'প্রোডাক্ট');
    }
  }

  Widget _buildCard(RecycleBinItem item) {
    final info = _entityInfo(item.entity);
    final busy = _busy.contains(item.id);
    final daysLeft = item.daysLeft;
    final urgent = daysLeft <= 3;
    final subtitleParts = [
      info.kind,
      if (item.subtitle != null && item.subtitle!.trim().isNotEmpty)
        NumberFormatter.englishToBengali(item.subtitle!),
    ];

    return Container(
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _surface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(info.icon, color: _onSurfaceVariant, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _displayTitle(item),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitleParts.join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 12,
                        color: _onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'মুছেছেন: ${DateFormatter.toBengaliDate(item.deletedAt.toLocal())}',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 12,
                        color: _onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (item.amount != null)
                    Text(
                      formatTaka(item.amount!.abs()),
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _onSurface,
                      ),
                    ),
                  const SizedBox(height: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: urgent
                          ? const Color(0xFFFEE2E2)
                          : const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${NumberFormatter.formatIntToBengali(daysLeft)} দিন বাকি',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: urgent ? _due : const Color(0xFFB45309),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : () => _deleteForever(item),
                  icon: const Icon(Icons.delete_forever_outlined, size: 18),
                  label: Text(
                    'স্থায়ীভাবে মুছুন',
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _due,
                    side: const BorderSide(color: Color(0xFFFCA5A5)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: busy ? null : () => _restore(item),
                  icon: busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.restore, size: 18),
                  label: Text(
                    'ফিরিয়ে আনুন',
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: _credit,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
