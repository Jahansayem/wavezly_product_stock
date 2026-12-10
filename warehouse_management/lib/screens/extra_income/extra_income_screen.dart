import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wavezly/models/partner_service.dart';
import 'package:wavezly/services/app_lock_service.dart';
import 'package:wavezly/services/partner_services_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/support_launcher.dart';
import 'package:wavezly/widgets/gradient_app_bar.dart';

/// বাড়তি আয় tab (Stitch screen "বাড়তি আয় (Extra Income)").
///
/// From top to bottom: a hero card, the partner service rows, an expert-advice
/// card and a carousel of success stories. The service rows come from the
/// Supabase `partner_services` table, so partners are added without an app
/// release. A row with a url opens it in the in-app browser, and a row without
/// one shows "শীঘ্রই আসছে".
class ExtraIncomeScreen extends StatefulWidget {
  const ExtraIncomeScreen({super.key, this.service});

  /// Injected in tests; defaults to the Supabase-backed service.
  final PartnerServicesService? service;

  @override
  State<ExtraIncomeScreen> createState() => _ExtraIncomeScreenState();
}

class _ExtraIncomeScreenState extends State<ExtraIncomeScreen> {
  late final PartnerServicesService _service =
      widget.service ?? PartnerServicesService();

  List<PartnerService>? _services;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cached = await _service.loadCached();
    if (mounted && cached != null && _services == null) {
      setState(() => _services = cached);
    }
    await _refresh();
  }

  Future<void> _refresh() async {
    final fresh = await _service.fetch();
    if (mounted) setState(() => _services = fresh);
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: ColorPalette.gray800,
          content: Text(
            message,
            style: GoogleFonts.notoSansBengali(color: Colors.white),
          ),
        ),
      );
  }

  Future<void> _openService(PartnerService service) async {
    if (service.isComingSoon) {
      _snack('শীঘ্রই আসছে');
      return;
    }
    final uri = Uri.tryParse(service.url!.trim());
    if (uri == null || !uri.hasScheme) {
      _snack('লিংকটি খোলা যায়নি');
      return;
    }
    final opened = await AppLockService.instance.runWithoutLock(() async {
      for (final mode in [
        LaunchMode.inAppBrowserView,
        LaunchMode.externalApplication,
      ]) {
        try {
          if (await launchUrl(uri, mode: mode)) return true;
        } catch (_) {
          // Try the next mode.
        }
      }
      return false;
    });
    if (!opened && mounted) _snack('লিংকটি খোলা যায়নি');
  }

  void _showContactSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ColorPalette.gray300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'বিজনেস এক্সপার্টের সাথে যোগাযোগ',
                style: GoogleFonts.hindSiliguri(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: ColorPalette.gray900,
                ),
              ),
              const SizedBox(height: 12),
              _ContactOption(
                icon: Icons.chat_outlined,
                color: const Color(0xFF25D366),
                title: 'WhatsApp-এ মেসেজ করুন',
                subtitle: 'সাধারণত কয়েক মিনিটের মধ্যে উত্তর দেওয়া হয়',
                onTap: () {
                  Navigator.pop(sheetContext);
                  SupportLauncher.openSupportChat(context);
                },
              ),
              const SizedBox(height: 8),
              _ContactOption(
                icon: Icons.call_outlined,
                color: ColorPalette.blue600,
                title: 'কল করুন',
                subtitle: SupportLauncher.supportCallNumber,
                onTap: () {
                  Navigator.pop(sheetContext);
                  SupportLauncher.callSupport(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = _services;
    return Scaffold(
      backgroundColor: ColorPalette.gray100,
      appBar: GradientAppBar(
        showBackButton: false,
        title: Text(
          'বাড়তি আয়',
          style: GoogleFonts.anekBangla(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            const _HeroCard(),
            const SizedBox(height: 16),
            if (services == null)
              for (var i = 0; i < 4; i++) ...[
                const _ServiceRowSkeleton(),
                const SizedBox(height: 12),
              ]
            else
              for (var i = 0; i < services.length; i++) ...[
                _ServiceRow(
                  service: services[i],
                  tint: _tints[i % _tints.length],
                  onTap: () => _openService(services[i]),
                ),
                const SizedBox(height: 12),
              ],
            const SizedBox(height: 4),
            _ExpertCard(onContact: _showContactSheet),
            const SizedBox(height: 20),
            const _SuccessStories(),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared styling

BoxDecoration _cardDecoration() => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: ColorPalette.gray200),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.04),
          offset: const Offset(0, 2),
          blurRadius: 4,
        ),
      ],
    );

/// (background, foreground) of a service row's icon tile, cycled by index.
const List<(Color, Color)> _tints = [
  (ColorPalette.blue50, ColorPalette.blue600),
  (Color(0xFFFFDF9E), Color(0xFF785900)),
  (ColorPalette.orange100, ColorPalette.orange600),
  (Color(0xFFFFDAD6), Color(0xFF93000A)),
];

const Map<String, IconData> _iconsByKey = {
  'local_shipping': Icons.local_shipping_outlined,
  'storefront': Icons.storefront_outlined,
  'bolt': Icons.bolt,
  'medical_services': Icons.medical_services_outlined,
  'payments': Icons.payments_outlined,
  'phone_android': Icons.phone_android,
  'school': Icons.school_outlined,
  'local_hospital': Icons.local_hospital_outlined,
  'shopping_cart': Icons.shopping_cart_outlined,
  'shopping_bag': Icons.shopping_bag_outlined,
  'account_balance': Icons.account_balance_outlined,
  'account_balance_wallet': Icons.account_balance_wallet_outlined,
  'credit_card': Icons.credit_card,
  'savings': Icons.savings_outlined,
  'receipt': Icons.receipt_long_outlined,
  'local_offer': Icons.local_offer_outlined,
  'inventory': Icons.inventory_2_outlined,
  'flight': Icons.flight_outlined,
  'health': Icons.health_and_safety_outlined,
  'insurance': Icons.verified_user_outlined,
  'support_agent': Icons.support_agent,
};

IconData partnerServiceIcon(String key) => _iconsByKey[key] ?? Icons.apps;

// ---------------------------------------------------------------------------
// Sections

class _HeroCard extends StatelessWidget {
  const _HeroCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'আপনার দোকান থেকে বাড়তি আয় করুন',
                  style: GoogleFonts.hindSiliguri(
                    fontSize: 20,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: ColorPalette.gray900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'সহজ ডিজিটাল সেবার মাধ্যমে প্রতিদিন অতিরিক্ত কমিশন ও মুনাফা অর্জন করুন।',
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 12,
                    height: 1.5,
                    color: ColorPalette.gray600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: ColorPalette.blue50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Icon(
                  Icons.storefront_outlined,
                  size: 52,
                  color: ColorPalette.blue600,
                ),
                Positioned(
                  right: 12,
                  top: 12,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Color(0xFFFDC003),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.trending_up,
                      size: 16,
                      color: ColorPalette.gray900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceRow extends StatelessWidget {
  const _ServiceRow({
    required this.service,
    required this.tint,
    required this.onTap,
  });

  final PartnerService service;
  final (Color, Color) tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: _cardDecoration(),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: tint.$1,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  partnerServiceIcon(service.icon),
                  color: tint.$2,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 15,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                        color: ColorPalette.gray900,
                      ),
                    ),
                    if (service.description.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        service.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.notoSansBengali(
                          fontSize: 12,
                          color: ColorPalette.gray600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right,
                size: 20,
                color: ColorPalette.gray500,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServiceRowSkeleton extends StatelessWidget {
  const _ServiceRowSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget bar(double widthFactor, double height) => FractionallySizedBox(
          widthFactor: widthFactor,
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: ColorPalette.gray100,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: ColorPalette.gray100,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                bar(0.8, 14),
                const SizedBox(height: 8),
                bar(0.55, 10),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpertCard extends StatelessWidget {
  const _ExpertCard({required this.onContact});

  final VoidCallback onContact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: ColorPalette.blue50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.support_agent,
                  size: 22,
                  color: ColorPalette.blue600,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'পরামর্শ নিন, ব্যবসা বাড়ান দ্বিগুণ',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: ColorPalette.gray900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'আমাদের বিজনেস এক্সপার্টদের থেকে পরামর্শ নিন',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 14,
                        color: ColorPalette.gray600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: onContact,
            icon: const Icon(Icons.call, size: 18),
            label: Text(
              'যোগাযোগ করুন',
              style: GoogleFonts.notoSansBengali(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: ColorPalette.blue600,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactOption extends StatelessWidget {
  const _ContactOption({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ColorPalette.gray50,
      borderRadius: BorderRadius.circular(12),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(icon, color: color),
        ),
        title: Text(
          title,
          style: GoogleFonts.notoSansBengali(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: ColorPalette.gray900,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: GoogleFonts.notoSansBengali(
            fontSize: 12,
            color: ColorPalette.gray600,
          ),
        ),
        trailing: const Icon(Icons.chevron_right, color: ColorPalette.gray500),
      ),
    );
  }
}

class _Story {
  const _Story(this.quote, this.name, this.city, this.tint);

  final String quote;
  final String name;
  final String city;
  final (Color, Color) tint;
}

class _SuccessStories extends StatefulWidget {
  const _SuccessStories();

  static const List<_Story> stories = [
    _Story(
      'হালখাতার মাধ্যমে মোবাইল রিচার্জ ও বিল পেমেন্ট সেবা চালু করে আমার দোকানে এখন প্রতিদিন বাড়তি আয় হচ্ছে।',
      'আব্দুল করিম',
      'ঢাকা',
      (ColorPalette.blue50, ColorPalette.blue600),
    ),
    _Story(
      'বিনা পুঁজিতে পণ্য বিক্রি করে মাসে ভালো কমিশন পাচ্ছি। ক্রেতারাও দোকানে এসে নতুন সেবা পেয়ে খুব খুশি।',
      'রফিকুল ইসলাম',
      'চট্টগ্রাম',
      (Color(0xFFFFDF9E), Color(0xFF785900)),
    ),
    _Story(
      'এক্সপার্টদের পরামর্শে দোকানের হিসাব গুছিয়ে নিয়েছি, এখন বাকি আদায়ও অনেক সহজ হয়েছে।',
      'নাসরিন আক্তার',
      'সিলেট',
      (ColorPalette.orange100, ColorPalette.orange600),
    ),
  ];

  @override
  State<_SuccessStories> createState() => _SuccessStoriesState();
}

class _SuccessStoriesState extends State<_SuccessStories> {
  final PageController _controller = PageController(viewportFraction: 0.86);
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const stories = _SuccessStories.stories;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ব্যবসায়িক সফলতার গল্প',
          style: GoogleFonts.hindSiliguri(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: ColorPalette.gray900,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 196,
          child: PageView.builder(
            controller: _controller,
            padEnds: false,
            itemCount: stories.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, i) => Padding(
              padding: const EdgeInsets.only(right: 12),
              child: _StoryCard(story: stories[i]),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < stories.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _page ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color:
                      i == _page ? ColorPalette.blue600 : ColorPalette.gray300,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _StoryCard extends StatelessWidget {
  const _StoryCard({required this.story});

  final _Story story;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.format_quote, size: 24, color: Color(0xFFFDC003)),
          const SizedBox(height: 6),
          Expanded(
            child: Text(
              '“${story.quote}”',
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.notoSansBengali(
                fontSize: 14,
                height: 1.55,
                color: ColorPalette.gray800,
              ),
            ),
          ),
          const Divider(height: 16, color: ColorPalette.gray200),
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: story.tint.$1,
                child: Text(
                  story.name.characters.first,
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: story.tint.$2,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    story.name,
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: ColorPalette.gray900,
                    ),
                  ),
                  Text(
                    story.city,
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 12,
                      color: ColorPalette.gray600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
