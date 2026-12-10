import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/customer.dart';
import 'package:wavezly/screens/marketing/sms_history_tab.dart';
import 'package:wavezly/screens/marketing/sms_pack_screen.dart';
import 'package:wavezly/screens/marketing/sms_recipient.dart';
import 'package:wavezly/screens/marketing/sms_recipient_picker.dart';
import 'package:wavezly/services/customer_service.dart';
import 'package:wavezly/services/sms_marketing_service.dart';
import 'package:wavezly/services/sms_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';

// Colours from the Stitch design of this screen (মার্কেটিং, Bulk SMS).
const _appBarYellow = ColorPalette.appBarStart;
const _primary = Color(0xFF2563EB);
const _primarySoft = Color(0xFFDBE1FF);
const _surface = ColorPalette.canvas;
const _outline = Color(0xFFC3C6D7);
const _onSurface = Color(0xFF191C1E);
const _onSurfaceVariant = Color(0xFF434655);

/// Placeholders the বাকি রিমাইন্ডার template fills in for each recipient.
const _namePlaceholder = '{নাম}';
const _duePlaceholder = '{বাকি}';

enum _Source { customer, employee, supplier, phonebook }

enum _Template { dueReminder, newOffer, eid }

/// মার্কেটিং: bulk SMS to customers, employees, suppliers and phonebook
/// contacts, with templates, a live segment counter and the shop signature.
/// Sending goes through the `send_sms` Edge Function and uses SMS credits.
class MarketingScreen extends StatefulWidget {
  const MarketingScreen({super.key});

  @override
  State<MarketingScreen> createState() => _MarketingScreenState();
}

class _MarketingScreenState extends State<MarketingScreen>
    with SingleTickerProviderStateMixin {
  final _marketing = SmsMarketingService();
  final _sms = SmsService();
  final _customerService = CustomerService();
  final _numberController = TextEditingController();
  final _messageController = TextEditingController();
  final _historyKey = GlobalKey<SmsHistoryTabState>();
  late final TabController _tabs;

  SmsBalance? _balance;
  ShopIdentity _shop = const ShopIdentity(name: 'Halkhata');
  final List<SmsRecipient> _recipients = [];
  _Source _source = _Source.customer;
  _Template? _template;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this)
      ..addListener(() => setState(() {}));
    _messageController.addListener(() => setState(() {}));
    _loadBalance();
    SmsService.loadShopIdentity().then((shop) {
      if (mounted) setState(() => _shop = shop);
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    _numberController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadBalance() async {
    try {
      final balance = await _marketing.getBalance();
      if (mounted) setState(() => _balance = balance);
    } catch (_) {
      // Offline: the pills show a dash until the next refresh.
    }
  }

  // ---------------------------------------------------------------------------
  // Recipients
  // ---------------------------------------------------------------------------

  void _addTypedNumber() {
    final s = AppStrings.of(context);
    final phone = normalizeBdMobile(_numberController.text);
    if (phone == null) {
      _toast(s.invalidMobileNumber);
      return;
    }
    setState(() {
      if (!_recipients.any((r) => r.phone == phone)) {
        _recipients.add(SmsRecipient(phone: phone));
      }
      _numberController.clear();
    });
  }

  Future<void> _pickFrom(_Source source) async {
    final s = AppStrings.of(context);
    setState(() => _source = source);

    List<SmsRecipient> candidates;
    try {
      candidates = source == _Source.phonebook
          ? await _phonebookContacts()
          : await _shopContacts(source);
    } on _PermissionDenied {
      _toast(s.contactsPermissionDenied);
      return;
    } catch (_) {
      _toast(s.noContactsWithPhone);
      return;
    }
    if (!mounted) return;

    final candidatePhones = candidates.map((c) => c.phone).toSet();
    final picked = await showSmsRecipientPicker(
      context: context,
      title: _sourceLabel(s, source),
      candidates: candidates,
      initiallySelected: _recipients.map((r) => r.phone).toSet(),
      showDue: source == _Source.customer,
    );
    if (picked == null || !mounted) return;

    setState(() {
      // The sheet is the truth for its own contacts: drop the ones unticked
      // there, keep everyone picked from elsewhere.
      _recipients.removeWhere((r) => candidatePhones.contains(r.phone));
      for (final p in picked) {
        if (!_recipients.contains(p)) _recipients.add(p);
      }
    });
  }

  Future<List<SmsRecipient>> _shopContacts(_Source source) async {
    final type = switch (source) {
      _Source.customer => 'customer',
      _Source.employee => 'employee',
      _Source.supplier => 'supplier',
      _Source.phonebook => throw StateError('not a shop contact'),
    };
    final all = await _customerService.getAllCustomers().first;
    final byPhone = <String, SmsRecipient>{};
    for (final Customer c in all) {
      if (c.customerType.toLowerCase() != type) continue;
      final phone = normalizeBdMobile(c.phone);
      if (phone == null) continue;
      byPhone.putIfAbsent(
        phone,
        () => SmsRecipient(phone: phone, name: c.name, due: c.totalDue),
      );
    }
    return byPhone.values.toList()
      ..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
  }

  Future<List<SmsRecipient>> _phonebookContacts() async {
    final granted = await FlutterContacts.requestPermission(readonly: true);
    if (!granted) throw const _PermissionDenied();
    final contacts = await FlutterContacts.getContacts(withProperties: true);
    final byPhone = <String, SmsRecipient>{};
    for (final c in contacts) {
      for (final p in c.phones) {
        final phone = normalizeBdMobile(p.number);
        if (phone == null) continue;
        byPhone.putIfAbsent(
          phone,
          () => SmsRecipient(phone: phone, name: c.displayName),
        );
      }
    }
    return byPhone.values.toList()
      ..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
  }

  Future<void> _showAllRecipients() async {
    final s = AppStrings.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  '${s.selectedRecipients} (${NumberFormatter.formatIntToBengali(_recipients.length)})',
                  style: GoogleFonts.anekBangla(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final r in List.of(_recipients))
                      ListTile(
                        title: Text(r.label, style: GoogleFonts.anekBangla()),
                        subtitle: Text(
                          NumberFormatter.englishToBengali(r.phone),
                          style: GoogleFonts.anekBangla(),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            setState(() => _recipients.remove(r));
                            setSheet(() {});
                            if (_recipients.isEmpty) {
                              Navigator.pop(sheetContext);
                            }
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Message
  // ---------------------------------------------------------------------------

  void _applyTemplate(_Template t) {
    final text = switch (t) {
      _Template.dueReminder =>
        'প্রিয় $_namePlaceholder, আপনার বাকি $_duePlaceholder। অনুগ্রহ করে দ্রুত পরিশোধ করুন।',
      _Template.newOffer =>
        'প্রিয় গ্রাহক, আমাদের দোকানে নতুন অফার চলছে! আজই চলে আসুন।',
      _Template.eid => 'ঈদ মোবারক! আপনাকে ও আপনার পরিবারকে জানাই ঈদের শুভেচ্ছা।',
    };
    setState(() {
      _template = t;
      _messageController.text = text;
      _messageController.selection =
          TextSelection.collapsed(offset: text.length);
    });
  }

  bool get _usesDue => _messageController.text.contains(_duePlaceholder);

  /// Whether [r] gets this message: a due reminder skips people who owe
  /// nothing or whose due is unknown.
  bool _receives(SmsRecipient r) => !_usesDue || (r.due ?? 0) > 0;

  /// The full SMS for [r]: placeholders filled, signature appended.
  String _messageFor(SmsRecipient? r) {
    var body = _messageController.text.trim();
    final name = r?.name?.trim();
    body = body.replaceAll(
      _namePlaceholder,
      (name == null || name.isEmpty) ? 'গ্রাহক' : name,
    );
    body = body.replaceAll(
      _duePlaceholder,
      NumberFormatter.formatCurrencyInt((r?.due ?? 0).abs()),
    );
    return '$body\n${_shop.signature}';
  }

  /// Counter for the box: the longest message any recipient gets.
  SmsSegmentInfo get _counter {
    final targets = _recipients.where(_receives);
    if (targets.isEmpty) return SmsService.countSegments(_messageFor(null));
    SmsSegmentInfo? longest;
    for (final r in targets) {
      final info = SmsService.countSegments(_messageFor(r));
      if (longest == null || info.units > longest.units) longest = info;
    }
    return longest!;
  }

  int get _totalCost => _recipients
      .where(_receives)
      .fold(0, (sum, r) => sum + SmsService.countSegments(_messageFor(r)).segments);

  // ---------------------------------------------------------------------------
  // Send
  // ---------------------------------------------------------------------------

  Future<void> _send() async {
    final s = AppStrings.of(context);
    if (_messageController.text.trim().isEmpty) {
      _toast(s.emptyMessage);
      return;
    }
    if (_numberController.text.trim().isNotEmpty) _addTypedNumber();
    if (_recipients.isEmpty) {
      _toast(s.noRecipients);
      return;
    }

    final targets = _recipients.where(_receives).toList();
    final skipped = _recipients.length - targets.length;
    if (targets.isEmpty) {
      _toast('বাছাই করা কারো কাছে বাকি নেই');
      return;
    }
    final cost = _totalCost;
    final balance = _balance?.sms;
    if (balance != null && cost > balance) {
      await _offerToBuy(needed: cost, balance: balance);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.confirmSendTitle, style: GoogleFonts.anekBangla()),
        content: Text(
          [
            '${NumberFormatter.formatIntToBengali(targets.length)} জনকে পাঠানো হবে।',
            'মোট ${NumberFormatter.formatIntToBengali(cost)} এসএমএস খরচ হবে।',
            if (skipped > 0)
              'বাকি নেই এমন ${NumberFormatter.formatIntToBengali(skipped)} জনকে বাদ দেওয়া হবে।',
          ].join('\n'),
          style: GoogleFonts.anekBangla(height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _primary),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(s.sendMessage),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _sending = true);
    final response = await _sms.sendViaServer(
      kind: SmsKind.marketing,
      messages: [
        for (final r in targets)
          SmsOutgoing(phone: r.phone, name: r.name, text: _messageFor(r)),
      ],
    );
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (response.balance != null) {
        _balance = SmsBalance(
          sms: response.balance!,
          minutes: _balance?.minutes ?? 0,
        );
      }
    });

    if (response.insufficientCredits) {
      await _offerToBuy(
        needed: response.needed ?? cost,
        balance: response.balance ?? 0,
      );
      return;
    }
    if (response.sent > 0) {
      final failedPart = response.failed > 0
          ? ', ${NumberFormatter.formatIntToBengali(response.failed)} জন ব্যর্থ'
          : '';
      _toast(
        '${NumberFormatter.formatIntToBengali(response.sent)} জনকে পাঠানো হয়েছে$failedPart',
      );
      setState(() => _recipients.clear());
    } else {
      _toast(response.message);
    }
    _historyKey.currentState?.refresh();
    _loadBalance();
  }

  Future<void> _offerToBuy({required int needed, required int balance}) async {
    final s = AppStrings.of(context);
    final buy = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.notEnoughSms, style: GoogleFonts.anekBangla()),
        content: Text(
          'দরকার ${NumberFormatter.formatIntToBengali(needed)} এসএমএস, আছে ${NumberFormatter.formatIntToBengali(balance)}।',
          style: GoogleFonts.anekBangla(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _primary),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(s.buySms),
          ),
        ],
      ),
    );
    if (buy == true) await _openBuySms();
  }

  Future<void> _openBuySms() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const SmsPackScreen()),
    );
    _loadBalance();
  }

  void _comingSoon() => _toast(AppStrings.of(context).soonAvailable);

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(message, style: GoogleFonts.anekBangla()),
        ),
      );
  }

  void _showHelp() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppStrings.of(context).marketingTitle,
            style: GoogleFonts.anekBangla()),
        content: Text(
          'ইংরেজি ম্যাসেজে ১৬০ ক্যারেক্টারে ১টি এসএমএস। বাংলা থাকলে ৭০ ক্যারেক্টারে ১টি এসএমএস; '
          'এর বেশি হলে প্রতি ৬৭ ক্যারেক্টারে ১টি করে।\n\n'
          'প্রতি প্রাপকের প্রতিটি এসএমএস-এর জন্য ১টি ক্রেডিট কাটা হয়। '
          'পাঠানো ব্যর্থ হলে ক্রেডিট ফেরত আসে।\n\n'
          '"বাকি রিমাইন্ডার"-এ $_namePlaceholder ও $_duePlaceholder প্রতিটি কাস্টমারের নাম ও বাকি দিয়ে পূরণ হয়।',
          style: GoogleFonts.anekBangla(height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(AppStrings.of(context).done),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  String _sourceLabel(AppStrings s, _Source source) => switch (source) {
        _Source.customer => s.recipientCustomers,
        _Source.employee => s.recipientEmployees,
        _Source.supplier => s.recipientSuppliers,
        _Source.phonebook => s.recipientPhonebook,
      };

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Theme(
      data: Theme.of(context).copyWith(
        textTheme: GoogleFonts.anekBanglaTextTheme(Theme.of(context).textTheme),
      ),
      child: Scaffold(
        backgroundColor: _surface,
        appBar: AppBar(
          backgroundColor: _appBarYellow,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: _onSurface),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            s.marketingTitle,
            style: GoogleFonts.anekBangla(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: _onSurface,
            ),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.help_outline, color: _onSurface),
              onPressed: _showHelp,
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(48),
            child: Container(
              color: Colors.white,
              child: TabBar(
                controller: _tabs,
                indicatorColor: _primary,
                indicatorSize: TabBarIndicatorSize.tab,
                labelColor: _primary,
                unselectedLabelColor: _onSurfaceVariant,
                labelStyle: GoogleFonts.anekBangla(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
                tabs: [
                  Tab(text: s.marketingTabSms),
                  Tab(text: s.marketingTabHistory),
                ],
              ),
            ),
          ),
        ),
        body: TabBarView(
          controller: _tabs,
          children: [
            _buildSmsTab(s),
            SmsHistoryTab(key: _historyKey, service: _marketing),
          ],
        ),
        bottomNavigationBar: _tabs.index == 0 ? _buildBottomBar(s) : null,
      ),
    );
  }

  Widget _buildSmsTab(AppStrings s) {
    return RefreshIndicator(
      onRefresh: _loadBalance,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: _BalanceCard(
                  icon: Icons.sms_outlined,
                  label: s.smsRemaining,
                  value: _balance?.sms,
                  action: s.buySms,
                  onAction: _openBuySms,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _BalanceCard(
                  icon: Icons.call_outlined,
                  label: s.minutesRemaining,
                  value: _balance?.minutes,
                  action: s.buyMinutes,
                  onAction: _comingSoon,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _card(child: _buildRecipients(s)),
          const SizedBox(height: 16),
          _card(child: _buildMessage(s)),
        ],
      ),
    );
  }

  Widget _card({required Widget child}) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _outline.withValues(alpha: 0.6)),
        ),
        child: child,
      );

  Widget _buildRecipients(AppStrings s) {
    const shown = 3;
    final extra = _recipients.length - shown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.mobileNumber,
          style: GoogleFonts.anekBangla(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: _onSurface,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _numberController,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addTypedNumber(),
                decoration: InputDecoration(
                  hintText: '01XXXXXXXXX',
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: _outline),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: _outline),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(
              style: FilledButton.styleFrom(
                backgroundColor: _primarySoft,
                foregroundColor: _primary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              // A typed number is added; otherwise open the picker of the
              // selected source.
              onPressed: () => _numberController.text.trim().isNotEmpty
                  ? _addTypedNumber()
                  : _pickFrom(_source),
              child: Text(
                s.pickNumbers,
                style: GoogleFonts.anekBangla(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final source in _Source.values)
              ChoiceChip(
                showCheckmark: false,
                selected: _source == source,
                selectedColor: _primarySoft,
                backgroundColor: Colors.white,
                side: BorderSide(
                  color: _source == source ? _primary : _outline,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(100),
                ),
                label: Text(_sourceLabel(s, source)),
                labelStyle: GoogleFonts.anekBangla(
                  fontWeight: FontWeight.w600,
                  color: _source == source ? _primary : _onSurface,
                ),
                onSelected: (_) => _pickFrom(source),
              ),
          ],
        ),
        if (_recipients.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in _recipients.take(shown))
                InputChip(
                  label: Text(r.shortLabel),
                  labelStyle: GoogleFonts.anekBangla(color: _onSurface),
                  backgroundColor: _surface,
                  side: BorderSide.none,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(100),
                  ),
                  onDeleted: () => setState(() => _recipients.remove(r)),
                ),
              if (extra > 0)
                ActionChip(
                  label: Text('+${NumberFormatter.formatIntToBengali(extra)} জন'),
                  labelStyle: GoogleFonts.anekBangla(
                    fontWeight: FontWeight.w600,
                    color: _primary,
                  ),
                  backgroundColor: _primarySoft,
                  side: BorderSide.none,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(100),
                  ),
                  onPressed: _showAllRecipients,
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildMessage(AppStrings s) {
    final counter = _counter;
    final cost = _totalCost;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final t in _Template.values) ...[
                ChoiceChip(
                  showCheckmark: false,
                  selected: _template == t,
                  selectedColor: _primarySoft,
                  backgroundColor: Colors.white,
                  side: BorderSide(color: _template == t ? _primary : _outline),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(100),
                  ),
                  label: Text(switch (t) {
                    _Template.dueReminder => s.templateDueReminder,
                    _Template.newOffer => s.templateNewOffer,
                    _Template.eid => s.templateEid,
                  }),
                  labelStyle: GoogleFonts.anekBangla(
                    fontWeight: FontWeight.w600,
                    color: _template == t ? _primary : _onSurface,
                  ),
                  onSelected: (_) => _applyTemplate(t),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _messageController,
          minLines: 5,
          maxLines: 8,
          maxLength: 900,
          buildCounter: (_, {required currentLength, required isFocused, maxLength}) =>
              null,
          decoration: InputDecoration(
            hintText: s.messageHint,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _outline),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _outline),
            ),
          ),
          style: GoogleFonts.anekBangla(fontSize: 16, color: _onSurface),
        ),
        const SizedBox(height: 8),
        Text(
          '${NumberFormatter.formatIntToBengali(counter.units)}/${NumberFormatter.formatIntToBengali(counter.displayLimit)} ${s.characters} • ${NumberFormatter.formatIntToBengali(counter.segments)} ${s.smsUnit}',
          style: GoogleFonts.anekBangla(fontSize: 13, color: _onSurfaceVariant),
        ),
        if (_recipients.isNotEmpty)
          Text(
            'মোট ${NumberFormatter.formatIntToBengali(cost)} এসএমএস খরচ হবে',
            style: GoogleFonts.anekBangla(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _primary,
            ),
          ),
        const Divider(height: 24),
        Text(
          _shop.signature,
          style: GoogleFonts.anekBangla(fontSize: 13, color: _onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _buildBottomBar(AppStrings s) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: _outline, width: 0.5)),
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _comingSoon,
                icon: const Icon(Icons.mic_none, color: _primary),
                label: Text(
                  s.sendVoiceMessage,
                  style: GoogleFonts.anekBangla(
                    fontWeight: FontWeight.w600,
                    color: _onSurface,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  side: const BorderSide(color: _outline),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: _sending ? null : _send,
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_outlined),
                label: Text(
                  _sending ? s.sending : s.sendMessage,
                  style: GoogleFonts.anekBangla(fontWeight: FontWeight.w700),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: _primary,
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionDenied implements Exception {
  const _PermissionDenied();
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.action,
    required this.onAction,
  });

  final IconData icon;
  final String label;
  final int? value;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _outline.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: _primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '$label: ${value == null ? '—' : NumberFormatter.formatIntToBengali(value!)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.anekBangla(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: onAction,
            child: Text(
              action,
              style: GoogleFonts.anekBangla(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
