import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:wavezly/models/customer.dart';
import 'package:wavezly/screens/dynamic_due_details_screen.dart';
import 'package:wavezly/screens/help_support_screen.dart';
import 'package:wavezly/screens/new_customer_page.dart';
import 'package:wavezly/services/customer_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/utils/phone_launcher.dart';

/// Contacts of the business: customers, suppliers and employees, each with
/// their due balance, a call button and voice search.
class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactTab {
  final String type;
  final String label;
  const _ContactTab(this.type, this.label);
}

const _tabs = [
  _ContactTab('customer', 'কাস্টমার'),
  _ContactTab('supplier', 'সাপ্লায়ার'),
  _ContactTab('employee', 'কর্মচারী'),
];

// Colours from the Stitch design of this screen.
const _appBarYellow = ColorPalette.appBarStart;
const _primary = Color(0xFF2563EB);
const _surface = ColorPalette.canvas;
const _card = ColorPalette.surface;
const _outline = Color(0xFFC3C6D7);
const _onSurface = Color(0xFF191C1E);
const _onSurfaceVariant = Color(0xFF434655);
const _credit = Color(0xFF16A34A);
const _due = Color(0xFFDC2626);

const _avatarColors = [
  (Color(0xFFDBE1FF), Color(0xFF004AC6)),
  (Color(0xFFFFDF9E), Color(0xFF261A00)),
  (Color(0xFFFFDBCD), Color(0xFF360F00)),
  (Color(0xFFFFDAD6), Color(0xFF93000A)),
];

class _ContactsScreenState extends State<ContactsScreen>
    with SingleTickerProviderStateMixin {
  final CustomerService _customerService = CustomerService();
  final TextEditingController _searchController = TextEditingController();
  final SpeechToText _speech = SpeechToText();
  late final TabController _tabController;
  late Stream<List<Customer>> _customersStream;

  bool _speechReady = false;
  bool _listening = false;
  String? _localeId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
    _customersStream = _customerService.getAllCustomers();
  }

  @override
  void dispose() {
    _speech.cancel();
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Data
  // ---------------------------------------------------------------------------

  List<Customer> _contactsFor(List<Customer> all, String type) {
    final query = _searchController.text.trim().toLowerCase();
    final phoneQuery = NumberFormatter.bengaliToEnglish(query)
        .replaceAll(RegExp('[^0-9]'), '');

    final list = all.where((c) {
      if (c.customerType.toLowerCase() != type) return false;
      if (query.isEmpty) return true;
      final name = (c.name ?? '').toLowerCase();
      final phone = NumberFormatter.bengaliToEnglish(c.phone ?? '')
          .replaceAll(RegExp('[^0-9]'), '');
      return name.contains(query) ||
          (phoneQuery.isNotEmpty && phone.contains(phoneQuery));
    }).toList()
      ..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
    return list;
  }

  // ---------------------------------------------------------------------------
  // Voice search
  // ---------------------------------------------------------------------------

  Future<void> _toggleListening() async {
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }

    if (!_speechReady) {
      try {
        _speechReady = await _speech.initialize(
          onStatus: (status) {
            if (!mounted) return;
            if (status == SpeechToText.doneStatus ||
                status == SpeechToText.notListeningStatus) {
              setState(() => _listening = false);
            }
          },
          onError: (_) {
            if (mounted) setState(() => _listening = false);
          },
        );
      } catch (_) {
        _speechReady = false;
      }
      if (_speechReady) _localeId = await _pickBanglaLocale();
    }

    if (!_speechReady) {
      _showMessage('ভয়েস সার্চ চালু করা যায়নি');
      return;
    }

    setState(() => _listening = true);
    await _speech.listen(
      onResult: _onSpeechResult,
      listenOptions: SpeechListenOptions(
        localeId: _localeId,
        cancelOnError: true,
      ),
    );
  }

  /// bn-BD when the device offers it, then any Bangla locale, else the
  /// device's default (null).
  Future<String?> _pickBanglaLocale() async {
    try {
      final locales = await _speech.locales();
      String norm(String id) => id.replaceAll('-', '_').toLowerCase();
      for (final l in locales) {
        if (norm(l.localeId) == 'bn_bd') return l.localeId;
      }
      for (final l in locales) {
        if (norm(l.localeId).startsWith('bn')) return l.localeId;
      }
    } catch (_) {}
    return null;
  }

  void _onSpeechResult(SpeechRecognitionResult result) {
    if (!mounted) return;
    final words = result.recognizedWords;
    _searchController.value = TextEditingValue(
      text: words,
      selection: TextSelection.collapsed(offset: words.length),
    );
    setState(() {
      if (result.finalResult) _listening = false;
    });
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: _due,
        content: Text(text, style: GoogleFonts.anekBangla(color: Colors.white)),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Navigation
  // ---------------------------------------------------------------------------

  void _addContact() {
    final type = _tabs[_tabController.index].type;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => NewCustomerPage(initialType: type)),
    );
  }

  void _openContact(Customer customer) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DynamicDueDetailsScreen(customer: customer),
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
          'যোগাযোগ',
          style: GoogleFonts.hindSiliguri(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: _onSurface,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const HelpSupportScreen()),
              ),
              child: Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: _primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.help_outline,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: ColoredBox(
            color: _card,
            child: TabBar(
              controller: _tabController,
              labelColor: _primary,
              unselectedLabelColor: _onSurfaceVariant,
              indicatorColor: _primary,
              indicatorWeight: 2,
              indicatorSize: TabBarIndicatorSize.tab,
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
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: _buildSearchField(),
          ),
          Expanded(
            child: StreamBuilder<List<Customer>>(
              stream: _customersStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: _primary),
                  );
                }
                final all = snapshot.data ?? const <Customer>[];
                return TabBarView(
                  controller: _tabController,
                  children: [
                    for (final t in _tabs)
                      _buildList(_contactsFor(all, t.type)),
                  ],
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildAddButton(),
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
                hintText: _listening ? 'বলুন, শুনছি…' : 'খোজ করুন',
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
            IconButton(
              tooltip: 'মুছুন',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close, color: _onSurfaceVariant, size: 20),
              onPressed: () => setState(_searchController.clear),
            ),
          IconButton(
            tooltip: 'ভয়েস সার্চ',
            visualDensity: VisualDensity.compact,
            icon: Icon(
              _listening ? Icons.mic : Icons.mic_none,
              color: _listening ? _due : _onSurfaceVariant,
              size: 22,
            ),
            onPressed: _toggleListening,
          ),
        ],
      ),
    );
  }

  Widget _buildList(List<Customer> contacts) {
    if (contacts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'কোনো যোগাযোগ পাওয়া যায়নি',
            textAlign: TextAlign.center,
            style: GoogleFonts.notoSansBengali(
              fontSize: 14,
              color: _onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Container(
          decoration: BoxDecoration(
            color: _card,
            border: Border.all(color: _outline),
            borderRadius: BorderRadius.circular(12),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < contacts.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: _outline.withValues(alpha: 0.6),
                  ),
                _ContactRow(
                  customer: contacts[i],
                  onTap: () => _openContact(contacts[i]),
                  onCall: () =>
                      PhoneLauncher.callNumber(context, contacts[i].phone),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAddButton() {
    const label = '+ নতুন কাস্টমার যুক্ত করুন';
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: _card,
        boxShadow: [
          BoxShadow(
            color: Color(0x0F111827),
            blurRadius: 10,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _addContact,
              style: ElevatedButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                label,
                style: GoogleFonts.notoSansBengali(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  final Customer customer;
  final VoidCallback onTap;
  final VoidCallback onCall;

  const _ContactRow({
    required this.customer,
    required this.onTap,
    required this.onCall,
  });

  String get _initial {
    final name = (customer.name ?? '').trim();
    if (name.isEmpty) return '?';
    final bangla = RegExp('[ঀ-৿]').firstMatch(name);
    return bangla?.group(0) ?? name[0].toUpperCase();
  }

  String get _phoneText {
    final phone = (customer.phone ?? '').trim();
    if (phone.isEmpty) return 'ফোন নম্বর নেই';
    return NumberFormatter.englishToBengali(phone);
  }

  @override
  Widget build(BuildContext context) {
    final colors = _avatarColors[
        (customer.name ?? '').hashCode.abs() % _avatarColors.length];
    final due = customer.totalDue;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration:
                  BoxDecoration(color: colors.$1, shape: BoxShape.circle),
              child: Text(
                _initial,
                style: GoogleFonts.notoSansBengali(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: colors.$2,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    customer.name ?? 'নাম নেই',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: _onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _phoneText,
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 12,
                      color: _onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (due != 0) ...[
              const SizedBox(width: 8),
              Text(
                '${due > 0 ? 'পাবো' : 'দিবো'} '
                '${formatTaka(due.abs())}',
                style: GoogleFonts.notoSansBengali(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: due > 0 ? _credit : _due,
                ),
              ),
            ],
            const SizedBox(width: 10),
            Material(
              color: _surface,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onCall,
                child: const SizedBox(
                  width: 32,
                  height: 32,
                  child: Icon(Icons.call, color: _primary, size: 18),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
