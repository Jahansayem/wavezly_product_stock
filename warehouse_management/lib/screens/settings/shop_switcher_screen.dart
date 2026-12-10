import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/screens/main_navigation.dart';
import 'package:wavezly/services/business_profile_service.dart';
import 'package:wavezly/services/shop_switch_service.dart';
import 'package:wavezly/utils/color_palette.dart';

/// দোকান পরিবর্তন করুন: lists the user's shops, switches the active one and
/// adds new shops.
class ShopSwitcherScreen extends StatefulWidget {
  const ShopSwitcherScreen({super.key});

  @override
  State<ShopSwitcherScreen> createState() => _ShopSwitcherScreenState();
}

class _ShopSwitcherScreenState extends State<ShopSwitcherScreen> {
  final BusinessProfileService _profiles = BusinessProfileService.instance;

  List<BusinessProfile> _shops = const [];
  bool _loading = true;
  bool _loadFailed = false;
  bool _busy = false;

  AppStrings get _strings => AppStrings.of(context);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      await _profiles.ensureResolved();
      final shops = await _profiles.listProfiles();
      if (!mounted) return;
      setState(() {
        _shops = shops;
        _loading = false;
      });
    } catch (e) {
      debugPrint('ShopSwitcher: load failed: $e');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  Future<void> _switchTo(BusinessProfile shop) async {
    if (_busy || shop.id == _profiles.activeBusinessId) return;
    final strings = _strings;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(strings.switchShopConfirm(shop.shopName), style: _body()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.no, style: _body()),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              strings.yes,
              style: _body(color: ColorPalette.blue600, weight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runSwitch(
      () => ShopSwitchService.instance.switchTo(shop),
      shop.shopName,
    );
  }

  Future<void> _addShop() async {
    if (_busy) return;
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _AddShopDialog(),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    await _runSwitch(
      () => ShopSwitchService.instance.createAndSwitch(name.trim()),
      name.trim(),
    );
  }

  Future<void> _runSwitch(
    Future<ShopSwitchOutcome> Function() action,
    String shopName,
  ) async {
    final strings = _strings;
    setState(() => _busy = true);
    ShopSwitchOutcome outcome;
    try {
      outcome = await action();
    } catch (e) {
      debugPrint('ShopSwitcher: switch failed: $e');
      outcome = ShopSwitchOutcome.failed;
    }
    if (!mounted) return;
    setState(() => _busy = false);

    switch (outcome) {
      case ShopSwitchOutcome.switched:
        // Rebuild every screen on top of the new shop's database.
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainNavigation()),
          (route) => false,
        );
        messenger.showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: ColorPalette.emerald600,
            content: Text(
              strings.shopSwitched(shopName),
              style: _body(color: Colors.white, weight: FontWeight.w600),
            ),
          ),
        );
        break;
      case ShopSwitchOutcome.alreadyActive:
        break;
      case ShopSwitchOutcome.offline:
        _snack(strings.shopSwitchOffline);
        break;
      case ShopSwitchOutcome.failed:
        _snack(strings.shopSwitchFailed);
        await _load();
        break;
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ColorPalette.mandy,
        content: Text(
          message,
          style: _body(color: Colors.white, weight: FontWeight.w600),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = _strings;
    return PopScope(
      canPop: !_busy,
      child: Stack(
        children: [
          Scaffold(
            backgroundColor: const Color(0xFFF8F9FA),
            appBar: AppBar(
              backgroundColor: const Color(0xFFFFC107),
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              titleSpacing: 0,
              iconTheme: const IconThemeData(color: Colors.black),
              title: Text(
                strings.switchShop,
                style: GoogleFonts.hindSiliguri(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.black,
                ),
              ),
            ),
            body: SafeArea(top: false, child: _buildBody(strings)),
            bottomNavigationBar: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: ElevatedButton.icon(
                  onPressed: _busy || _loading ? null : _addShop,
                  icon: const Icon(Icons.add_business_rounded),
                  label: Text(
                    strings.addShop,
                    style: _body(color: Colors.black, weight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFC107),
                    foregroundColor: Colors.black,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_busy)
            ColoredBox(
              color: Colors.black54,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                    const SizedBox(height: 16),
                    Material(
                      color: Colors.transparent,
                      child: Text(
                        strings.switchingShop,
                        style: _body(
                          color: Colors.white,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBody(AppStrings strings) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadFailed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(strings.shopListLoadFailed, style: _body()),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _load, child: Text(strings.retry)),
          ],
        ),
      );
    }
    if (_shops.isEmpty) {
      return Center(child: Text(strings.noShops, style: _body()));
    }

    final activeId = _profiles.activeBusinessId;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            strings.shopListTitle,
            style: _body(
              fontSize: 12,
              weight: FontWeight.w700,
              color: ColorPalette.gray500,
            ),
          ),
          const SizedBox(height: 10),
          for (final shop in _shops)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ShopTile(
                shop: shop,
                active: shop.id == activeId,
                activeLabel: strings.activeShop,
                onTap: () => _switchTo(shop),
              ),
            ),
        ],
      ),
    );
  }
}

class _ShopTile extends StatelessWidget {
  const _ShopTile({
    required this.shop,
    required this.active,
    required this.activeLabel,
    required this.onTap,
  });

  final BusinessProfile shop;
  final bool active;
  final String activeLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: active ? null : onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: active ? ColorPalette.blue600 : ColorPalette.gray200,
              width: active ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: ColorPalette.blue600.withValues(alpha: 0.12),
                child: Text(
                  shop.shopName.characters.first.toUpperCase(),
                  style: _body(
                    fontSize: 16,
                    weight: FontWeight.w700,
                    color: ColorPalette.blue600,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  shop.shopName,
                  style: _body(fontSize: 15, weight: FontWeight.w700),
                ),
              ),
              if (active)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      activeLabel,
                      style: _body(
                        fontSize: 12,
                        weight: FontWeight.w700,
                        color: ColorPalette.blue600,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.check_circle_rounded,
                      color: ColorPalette.blue600,
                    ),
                  ],
                )
              else
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: ColorPalette.gray400,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddShopDialog extends StatefulWidget {
  const _AddShopDialog();

  @override
  State<_AddShopDialog> createState() => _AddShopDialogState();
}

class _AddShopDialogState extends State<_AddShopDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _error = AppStrings.of(context).shopNameRequired);
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return AlertDialog(
      title: Text(strings.addShop, style: _body(weight: FontWeight.w700)),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText: strings.shopNameLabel,
          errorText: _error,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel, style: _body()),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(
            strings.create,
            style: _body(color: ColorPalette.blue600, weight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

TextStyle _body({
  double fontSize = 14,
  FontWeight weight = FontWeight.w500,
  Color color = ColorPalette.gray700,
}) {
  return GoogleFonts.hindSiliguri(
    fontSize: fontSize,
    fontWeight: weight,
    color: color,
    height: 1.2,
  );
}
