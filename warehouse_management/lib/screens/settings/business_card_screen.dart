import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/user_profile.dart';
import 'package:wavezly/screens/profile_edit_screen.dart';
import 'package:wavezly/services/app_lock_service.dart';
import 'package:wavezly/services/business_profile_service.dart';
import 'package:wavezly/services/user_service.dart';
import 'package:wavezly/utils/color_palette.dart';

enum CardTemplate { classic, modern, dark, minimal }

/// বিজনেস কার্ড: a shareable card built from the active shop's name
/// (`user_business_profiles.shop_name`) and the owner's `profiles` row.
/// Shows how complete the profile is, lets the user pick one of four
/// templates, and downloads (gallery), prints or shares the card as a PNG.
class BusinessCardScreen extends StatefulWidget {
  final UserProfile? initialProfile;

  const BusinessCardScreen({super.key, this.initialProfile});

  @override
  State<BusinessCardScreen> createState() => _BusinessCardScreenState();
}

class _BusinessCardScreenState extends State<BusinessCardScreen> {
  static const String _templateKey = 'business_card_template';

  final UserService _userService = UserService();
  final GlobalKey _cardKey = GlobalKey();

  UserProfile? _profile;
  String? _shopName;
  CardTemplate _template = CardTemplate.classic;
  bool _isLoading = true;
  bool _isBusy = false;

  AppStrings get _strings => AppStrings.of(context);

  @override
  void initState() {
    super.initState();
    _profile = widget.initialProfile;
    _shopName = BusinessProfileService.instance.activeShopName;
    _loadTemplate();
    _load();
  }

  Future<void> _loadTemplate() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_templateKey);
    final template = CardTemplate.values.where((t) => t.name == name);
    if (template.isNotEmpty && mounted) {
      setState(() => _template = template.first);
    }
  }

  Future<void> _selectTemplate(CardTemplate template) async {
    setState(() => _template = template);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_templateKey, template.name);
  }

  Future<void> _load() async {
    UserProfile? profile;
    String? shopName;
    try {
      profile = await _userService.getCurrentUserProfile();
    } catch (e) {
      debugPrint('BusinessCard: profile load failed: $e');
    }
    try {
      shopName = await BusinessProfileService.instance.fetchActiveShopName();
    } catch (e) {
      debugPrint('BusinessCard: shop name load failed: $e');
      shopName = BusinessProfileService.instance.activeShopName;
    }
    if (!mounted) return;
    setState(() {
      _profile = profile ?? _profile;
      final name = shopName?.trim();
      if (name != null && name.isNotEmpty) _shopName = name;
      _isLoading = false;
    });
  }

  // ---------------------------------------------------------------- data

  String? _clean(String? value) {
    final text = value?.trim();
    return text == null || text.isEmpty ? null : text;
  }

  String? get _phone => _clean(_profile?.phone);
  String? get _email => _clean(_profile?.email);
  String? get _address => _clean(_profile?.address);
  String? get _ownerName => _clean(_profile?.name);
  String? get _avatarUrl => _clean(_profile?.avatarUrl);
  String get _displayShopName => _clean(_shopName) ?? _ownerName ?? 'Halkhata';

  /// (label, filled) for each field the card uses.
  List<(String, bool)> get _fields {
    final s = _strings;
    return [
      (s.cardFieldShopName, _clean(_shopName) != null),
      (s.cardFieldOwnerName, _ownerName != null),
      (s.cardFieldPhone, _phone != null),
      (s.cardFieldAddress, _address != null),
      (s.cardFieldEmail, _email != null),
      (s.cardFieldPhoto, _avatarUrl != null),
    ];
  }

  double get _completion {
    final fields = _fields;
    return fields.where((f) => f.$2).length / fields.length;
  }

  Future<void> _openProfileEdit() async {
    final profile = _profile;
    if (profile == null) {
      _snack(_strings.genericRetryError, error: true);
      return;
    }
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileEditScreen(initialProfile: profile),
      ),
    );
    if (updated == true && mounted) {
      await _load();
    }
  }

  // ------------------------------------------------------------- actions

  Future<Uint8List?> _capturePng() async {
    final boundary =
        _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 4);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes?.buffer.asUint8List();
  }

  String get _fileStem {
    final ts = DateTime.now().millisecondsSinceEpoch;
    return 'business_card_$ts';
  }

  Future<void> _runAction(Future<void> Function(Uint8List png) action) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final png = await _capturePng();
      if (png == null) throw StateError('Card not rendered');
      await action(png);
    } catch (e) {
      debugPrint('BusinessCard: action failed: $e');
      if (mounted) _snack(_strings.genericRetryError, error: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _download() => _runAction((png) async {
        final strings = _strings;
        final granted = await AppLockService.instance.runWithoutLock(
          () async => await Gal.hasAccess() || await Gal.requestAccess(),
        );
        if (!granted) {
          if (mounted) _snack(strings.cardGalleryDenied, error: true);
          return;
        }
        await Gal.putImageBytes(png, name: _fileStem);
        if (mounted) _snack(strings.cardSavedToGallery);
      });

  Future<void> _print() => _runAction((png) async {
        // Print at real business-card size (3.5 × 2 in) centred on A4.
        final doc = pw.Document();
        doc.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            build: (_) => pw.Center(
              child: pw.Image(
                pw.MemoryImage(png),
                width: 3.5 * PdfPageFormat.inch,
                height: 2 * PdfPageFormat.inch,
                fit: pw.BoxFit.fill,
              ),
            ),
          ),
        );
        await AppLockService.instance.runWithoutLock(
          () => Printing.layoutPdf(
            name: '$_fileStem.pdf',
            onLayout: (_) async => doc.save(),
          ),
        );
      });

  Future<void> _share() => _runAction((png) async {
        final dir = await getTemporaryDirectory();
        final file = File(p.join(dir.path, '$_fileStem.png'));
        await file.writeAsBytes(png, flush: true);
        final text = [_displayShopName, if (_phone != null) _phone!].join('\n');
        await AppLockService.instance.runWithoutLock(
          () => SharePlus.instance.share(
            ShareParams(
              files: [XFile(file.path, mimeType: 'image/png')],
              text: text,
            ),
          ),
        );
      });

  void _snack(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? ColorPalette.mandy : ColorPalette.nileBlue,
        content: Text(
          message,
          style: GoogleFonts.hindSiliguri(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final strings = _strings;
    return Scaffold(
      backgroundColor: ColorPalette.slate50,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: ColorPalette.slate800,
        elevation: 0.5,
        title: Text(
          strings.businessCard,
          style: GoogleFonts.hindSiliguri(
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
      ),
      body: _isLoading && _profile == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  _buildCompletionCard(),
                  const SizedBox(height: 20),
                  RepaintBoundary(
                    key: _cardKey,
                    child: _BusinessCard(
                      template: _template,
                      shopName: _displayShopName,
                      ownerName: _ownerName,
                      phone: _phone,
                      email: _email,
                      address: _address,
                      avatarUrl: _avatarUrl,
                      scanLabel: strings.cardScanToCall,
                    ),
                  ),
                  if (_phone == null) ...[
                    const SizedBox(height: 8),
                    Text(
                      strings.cardAddPhoneForQr,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.hindSiliguri(
                        color: ColorPalette.gray500,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    strings.cardChooseTemplate,
                    style: GoogleFonts.hindSiliguri(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: ColorPalette.slate800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildTemplatePicker(),
                  const SizedBox(height: 24),
                  _buildActions(),
                ],
              ),
            ),
    );
  }

  Widget _buildCompletionCard() {
    final strings = _strings;
    final completion = _completion;
    final percent = (completion * 100).round();
    final missing = _fields.where((f) => !f.$2).map((f) => f.$1).toList();
    final complete = missing.isEmpty;
    final color = complete
        ? ColorPalette.emerald600
        : (completion >= 0.5
            ? ColorPalette.blue600
            : ColorPalette.warningAmber);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ColorPalette.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  strings.cardProfileCompletion,
                  style: GoogleFonts.hindSiliguri(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: ColorPalette.slate800,
                  ),
                ),
              ),
              Text(
                '$percent%',
                style: GoogleFonts.notoSans(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: completion,
              minHeight: 8,
              color: color,
              backgroundColor: ColorPalette.slate100,
            ),
          ),
          if (!complete) ...[
            const SizedBox(height: 12),
            Text(
              strings.cardMissing,
              style: GoogleFonts.hindSiliguri(
                fontSize: 13,
                color: ColorPalette.gray500,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final label in missing)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: ColorPalette.slate100,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      label,
                      style: GoogleFonts.hindSiliguri(
                        fontSize: 12,
                        color: ColorPalette.slate700,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _profile == null ? null : _openProfileEdit,
              icon: Icon(
                complete ? Icons.edit_outlined : Icons.person_add_alt_1_outlined,
                size: 18,
              ),
              label: Text(
                complete
                    ? strings.cardEditProfile
                    : strings.cardCompleteProfile,
                style: GoogleFonts.hindSiliguri(fontWeight: FontWeight.w600),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: ColorPalette.blue600,
                side: const BorderSide(color: ColorPalette.blue600),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _templateLabel(CardTemplate template) {
    final s = _strings;
    switch (template) {
      case CardTemplate.classic:
        return s.cardTemplateClassic;
      case CardTemplate.modern:
        return s.cardTemplateModern;
      case CardTemplate.dark:
        return s.cardTemplateDark;
      case CardTemplate.minimal:
        return s.cardTemplateMinimal;
    }
  }

  Widget _buildTemplatePicker() {
    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: CardTemplate.values.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final template = CardTemplate.values[index];
          final selected = template == _template;
          final style = _CardStyle.of(template);
          return GestureDetector(
            onTap: () => _selectTemplate(template),
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 104,
                  height: 60,
                  decoration: BoxDecoration(
                    color: style.background,
                    gradient: style.gradient,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected
                          ? ColorPalette.blue600
                          : ColorPalette.slate200,
                      width: selected ? 2.5 : 1,
                    ),
                  ),
                  child: Stack(
                    children: [
                      if (template == CardTemplate.classic)
                        Positioned(
                          left: 0,
                          top: 0,
                          bottom: 0,
                          child: Container(width: 8, color: style.accent),
                        ),
                      Center(
                        child: Icon(
                          Icons.qr_code_2_rounded,
                          color: style.primaryText.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _templateLabel(template),
                  style: GoogleFonts.hindSiliguri(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? ColorPalette.blue600
                        : ColorPalette.slate700,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildActions() {
    final strings = _strings;
    Widget button(
      IconData icon,
      String label,
      VoidCallback onTap, {
      bool primary = false,
    }) {
      final style = primary
          ? FilledButton.styleFrom(
              backgroundColor: ColorPalette.blue600,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            )
          : FilledButton.styleFrom(
              backgroundColor: ColorPalette.blue50,
              foregroundColor: ColorPalette.blue600,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            );
      return Expanded(
        child: FilledButton.icon(
          onPressed: _isBusy ? null : onTap,
          style: style,
          icon: Icon(icon, size: 18),
          label: Text(
            label,
            style: GoogleFonts.hindSiliguri(fontWeight: FontWeight.w600),
          ),
        ),
      );
    }

    return Row(
      children: [
        button(Icons.download_rounded, strings.cardDownload, _download),
        const SizedBox(width: 10),
        button(Icons.print_outlined, strings.cardPrint, _print),
        const SizedBox(width: 10),
        button(Icons.share_outlined, strings.share, _share, primary: true),
      ],
    );
  }
}

// ------------------------------------------------------------------ card

class _CardStyle {
  final Color background;
  final Gradient? gradient;
  final Color primaryText;
  final Color secondaryText;
  final Color accent;
  final Border? border;

  const _CardStyle({
    required this.background,
    this.gradient,
    required this.primaryText,
    required this.secondaryText,
    required this.accent,
    this.border,
  });

  static _CardStyle of(CardTemplate template) {
    switch (template) {
      case CardTemplate.classic:
        return const _CardStyle(
          background: Colors.white,
          primaryText: ColorPalette.slate900,
          secondaryText: ColorPalette.slate600,
          accent: ColorPalette.blue600,
        );
      case CardTemplate.modern:
        return const _CardStyle(
          background: ColorPalette.blue600,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [ColorPalette.blue600, ColorPalette.tealPrimaryBrand],
          ),
          primaryText: Colors.white,
          secondaryText: Color(0xE6FFFFFF),
          accent: Colors.white,
        );
      case CardTemplate.dark:
        return const _CardStyle(
          background: ColorPalette.slate900,
          primaryText: Colors.white,
          secondaryText: ColorPalette.slate300,
          accent: ColorPalette.warningAmber,
        );
      case CardTemplate.minimal:
        return const _CardStyle(
          background: Colors.white,
          primaryText: ColorPalette.slate900,
          secondaryText: ColorPalette.gray500,
          accent: ColorPalette.slate400,
          border: Border.fromBorderSide(
            BorderSide(color: ColorPalette.slate200),
          ),
        );
    }
  }
}

/// The card itself, at the 3.5 : 2 ratio of a printed business card.
class _BusinessCard extends StatelessWidget {
  final CardTemplate template;
  final String shopName;
  final String? ownerName;
  final String? phone;
  final String? email;
  final String? address;
  final String? avatarUrl;
  final String scanLabel;

  const _BusinessCard({
    required this.template,
    required this.shopName,
    required this.ownerName,
    required this.phone,
    required this.email,
    required this.address,
    required this.avatarUrl,
    required this.scanLabel,
  });

  @override
  Widget build(BuildContext context) {
    final style = _CardStyle.of(template);
    return AspectRatio(
      aspectRatio: 3.5 / 2,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: style.background,
          gradient: style.gradient,
          borderRadius: BorderRadius.circular(14),
          border: style.border,
          boxShadow: const [
            BoxShadow(
              color: Color(0x1A000000),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Scale everything from the card width so the PNG looks the
            // same on every screen size.
            final unit = constraints.maxWidth / 350;
            return template == CardTemplate.minimal
                ? _buildMinimal(style, unit)
                : _buildStandard(style, unit);
          },
        ),
      ),
    );
  }

  Widget _avatar(_CardStyle style, double size) {
    final url = avatarUrl;
    final initial = shopName.characters.first.toUpperCase();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: style.accent.withValues(alpha: 0.15),
        border: Border.all(color: style.accent, width: 1.5),
        image: url == null
            ? null
            : DecorationImage(
                image: CachedNetworkImageProvider(url),
                fit: BoxFit.cover,
              ),
      ),
      alignment: Alignment.center,
      child: url == null
          ? Text(
              initial,
              style: GoogleFonts.notoSansBengali(
                fontSize: size * 0.45,
                fontWeight: FontWeight.w700,
                color: style.accent == Colors.white
                    ? Colors.white
                    : style.accent,
              ),
            )
          : null,
    );
  }

  Widget _qr(_CardStyle style, double size, double unit) {
    final number = phone;
    if (number == null) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: EdgeInsets.all(4 * unit),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6 * unit),
          ),
          child: QrImageView(
            data: 'tel:$number',
            size: size,
            padding: EdgeInsets.zero,
            backgroundColor: Colors.white,
            eyeStyle: const QrEyeStyle(
              eyeShape: QrEyeShape.square,
              color: ColorPalette.slate900,
            ),
            dataModuleStyle: const QrDataModuleStyle(
              dataModuleShape: QrDataModuleShape.square,
              color: ColorPalette.slate900,
            ),
          ),
        ),
        SizedBox(height: 4 * unit),
        Text(
          scanLabel,
          style: GoogleFonts.hindSiliguri(
            fontSize: 8 * unit,
            color: style.secondaryText,
          ),
        ),
      ],
    );
  }

  Widget _infoLine(IconData icon, String text, _CardStyle style, double unit) {
    return Padding(
      padding: EdgeInsets.only(top: 3 * unit),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 11 * unit, color: style.accent),
          SizedBox(width: 5 * unit),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.hindSiliguri(
                fontSize: 10 * unit,
                height: 1.25,
                color: style.secondaryText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _contactLines(_CardStyle style, double unit) => [
        if (phone != null) _infoLine(Icons.phone_rounded, phone!, style, unit),
        if (email != null) _infoLine(Icons.email_outlined, email!, style, unit),
        if (address != null)
          _infoLine(Icons.location_on_outlined, address!, style, unit),
      ];

  Widget _buildStandard(_CardStyle style, double unit) {
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          children: [
            _avatar(style, 38 * unit),
            SizedBox(width: 10 * unit),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    shopName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.hindSiliguri(
                      fontSize: 17 * unit,
                      height: 1.15,
                      fontWeight: FontWeight.w700,
                      color: style.primaryText,
                    ),
                  ),
                  if (ownerName != null && ownerName != shopName)
                    Text(
                      ownerName!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.hindSiliguri(
                        fontSize: 11 * unit,
                        fontWeight: FontWeight.w600,
                        color: style.secondaryText,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 8 * unit),
        Container(width: 36 * unit, height: 2 * unit, color: style.accent),
        SizedBox(height: 4 * unit),
        ..._contactLines(style, unit),
      ],
    );

    return Stack(
      children: [
        if (template == CardTemplate.classic)
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: Container(width: 8 * unit, color: style.accent),
          ),
        if (template == CardTemplate.dark)
          Positioned(
            right: -40 * unit,
            top: -40 * unit,
            child: Container(
              width: 120 * unit,
              height: 120 * unit,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: style.accent.withValues(alpha: 0.12),
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            (template == CardTemplate.classic ? 22 : 18) * unit,
            16 * unit,
            16 * unit,
            14 * unit,
          ),
          child: Row(
            children: [
              Expanded(child: details),
              if (phone != null) ...[
                SizedBox(width: 12 * unit),
                _qr(style, 72 * unit, unit),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMinimal(_CardStyle style, double unit) {
    return Padding(
      padding: EdgeInsets.all(16 * unit),
      child: Row(
        children: [
          if (phone != null) ...[
            _qr(style, 64 * unit, unit),
            SizedBox(width: 14 * unit),
            Container(
              width: 1,
              height: double.infinity,
              color: ColorPalette.slate200,
            ),
            SizedBox(width: 14 * unit),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  shopName.toUpperCase(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.hindSiliguri(
                    fontSize: 16 * unit,
                    height: 1.15,
                    letterSpacing: 0.5,
                    fontWeight: FontWeight.w700,
                    color: style.primaryText,
                  ),
                ),
                if (ownerName != null && ownerName != shopName)
                  Text(
                    ownerName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.hindSiliguri(
                      fontSize: 11 * unit,
                      color: style.secondaryText,
                    ),
                  ),
                SizedBox(height: 6 * unit),
                ..._contactLines(style, unit),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
