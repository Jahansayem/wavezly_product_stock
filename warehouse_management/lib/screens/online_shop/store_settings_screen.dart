import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:wavezly/config/online_shop_config.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/online_store.dart';
import 'package:wavezly/services/app_lock_service.dart';
import 'package:wavezly/services/online_store_service.dart';
import 'package:wavezly/utils/color_palette.dart';

const Color _pageBg = ColorPalette.canvas;
const Color _border = ColorPalette.gray200;
const Color _accent = ColorPalette.blue600;
const Color _accentTint = Color(0xFFDBE1FF);
const Color _ok = Color(0xFF16A34A);

enum _SlugState { checking, available, taken, invalid, error }

/// স্টোর সেটিংস: the online store's cover and logo, link (slug), details,
/// delivery charges, payment methods and the live switch. Saved in the
/// server-only `online_stores` table.
class StoreSettingsScreen extends StatefulWidget {
  /// Prefills the shop name (and the link) when the store is not set up yet.
  final String? initialShopName;

  const StoreSettingsScreen({super.key, this.initialShopName});

  @override
  State<StoreSettingsScreen> createState() => _StoreSettingsScreenState();
}

class _StoreSettingsScreenState extends State<StoreSettingsScreen> {
  final OnlineStoreService _service = OnlineStoreService();

  final _name = TextEditingController();
  final _slug = TextEditingController();
  final _description = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _facebook = TextEditingController();
  final _inside = TextEditingController();
  final _outside = TextEditingController();

  bool _loading = true;
  bool _loadFailed = false;
  bool _saving = false;
  bool _uploadingLogo = false;
  bool _uploadingCover = false;

  String? _logoUrl;
  String? _coverUrl;

  /// Image URLs as last saved, to clean up replaced uploads.
  String? _savedLogoUrl;
  String? _savedCoverUrl;

  bool _cod = true;
  bool _bkash = false;
  bool _nagad = false;
  bool _isLive = false;

  String? _nameError;
  _SlugState _slugState = _SlugState.available;
  Timer? _slugDebounce;
  int _slugRequest = 0;

  AppStrings get _strings => AppStrings.of(context);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _slugDebounce?.cancel();
    for (final c in [
      _name,
      _slug,
      _description,
      _phone,
      _address,
      _facebook,
      _inside,
      _outside,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    OnlineStore? store;
    try {
      store = await _service.fetchMyStore();
    } catch (e) {
      debugPrint('StoreSettings: load failed: $e');
      if (mounted) {
        setState(() {
          _loading = false;
          _loadFailed = true;
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      if (store != null) {
        _name.text = store.name;
        _slug.text = store.slug;
        _description.text = store.description ?? '';
        _phone.text = store.phone ?? '';
        _address.text = store.address ?? '';
        _facebook.text = store.facebookUrl ?? '';
        _inside.text = _formatAmount(store.deliveryInsideDhaka);
        _outside.text = _formatAmount(store.deliveryOutsideDhaka);
        _logoUrl = _savedLogoUrl = store.logoUrl;
        _coverUrl = _savedCoverUrl = store.coverUrl;
        _cod = store.codEnabled;
        _bkash = store.bkashEnabled;
        _nagad = store.nagadEnabled;
        _isLive = store.isLive;
      } else {
        final name = widget.initialShopName?.trim() ?? '';
        _name.text = name;
        _slug.text = _suggestSlug(name);
        _inside.text = '60';
        _outside.text = '120';
      }
      _loading = false;
    });
    if (store == null) _checkSlug(_slug.text);
  }

  String _suggestSlug(String name) {
    var slug = onlineStoreSlug(name, _service.currentUserId);
    if (slug.length > 30) slug = slug.substring(0, 30);
    if (slug.length < 3) slug = slug.padRight(3, '0');
    return slug;
  }

  static String _formatAmount(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(2);

  /// Parses an amount typed with Bangla or English digits; null when invalid.
  static double? _parseAmount(String raw) {
    const bangla = '০১২৩৪৫৬৭৮৯';
    final ascii = raw.trim().split('').map((c) {
      final i = bangla.indexOf(c);
      return i >= 0 ? '$i' : c;
    }).join();
    if (ascii.isEmpty) return 0;
    final value = double.tryParse(ascii);
    return value == null || value < 0 ? null : value;
  }

  // ---- Slug availability ----

  void _onSlugChanged(String value) {
    _slugDebounce?.cancel();
    final slug = value.trim();
    if (!OnlineStore.isValidSlug(slug)) {
      _slugRequest++;
      setState(() => _slugState = _SlugState.invalid);
      return;
    }
    setState(() => _slugState = _SlugState.checking);
    _slugDebounce =
        Timer(const Duration(milliseconds: 400), () => _checkSlug(slug));
  }

  Future<void> _checkSlug(String slug) async {
    if (!OnlineStore.isValidSlug(slug)) {
      setState(() => _slugState = _SlugState.invalid);
      return;
    }
    final request = ++_slugRequest;
    setState(() => _slugState = _SlugState.checking);
    _SlugState next;
    try {
      next = await _service.isSlugAvailable(slug)
          ? _SlugState.available
          : _SlugState.taken;
    } catch (e) {
      debugPrint('StoreSettings: slug check failed: $e');
      next = _SlugState.error;
    }
    if (!mounted || request != _slugRequest) return;
    setState(() => _slugState = next);
  }

  // ---- Images ----

  Future<void> _pickImage({required bool cover}) async {
    if (cover ? _uploadingCover : _uploadingLogo) return;
    final picked = await AppLockService.instance.runWithoutLock(
      () => ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: cover ? 1600 : 512,
        imageQuality: 85,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => cover ? _uploadingCover = true : _uploadingLogo = true);
    try {
      final file = File(picked.path);
      final url = cover
          ? await _service.uploadCover(file)
          : await _service.uploadLogo(file);
      final previous = cover ? _coverUrl : _logoUrl;
      final saved = cover ? _savedCoverUrl : _savedLogoUrl;
      if (previous != null && previous != saved) {
        _service.deleteImage(previous);
      }
      if (!mounted) return;
      setState(() => cover ? _coverUrl = url : _logoUrl = url);
    } catch (e) {
      debugPrint('StoreSettings: upload failed: $e');
      if (mounted) _snack(_strings.paymentUploadFailed, error: true);
    } finally {
      if (mounted) {
        setState(
          () => cover ? _uploadingCover = false : _uploadingLogo = false,
        );
      }
    }
  }

  // ---- Save ----

  bool get _busy => _saving || _uploadingLogo || _uploadingCover;

  bool get _canSave =>
      !_busy &&
      _slugState != _SlugState.checking &&
      _slugState != _SlugState.taken &&
      _slugState != _SlugState.invalid;

  Future<void> _save() async {
    if (!_canSave) return;
    final strings = _strings;
    final userId = _service.currentUserId;
    if (userId == null) return;

    final name = _name.text.trim();
    final slug = _slug.text.trim();
    final inside = _parseAmount(_inside.text);
    final outside = _parseAmount(_outside.text);
    setState(
        () => _nameError = name.isEmpty ? strings.storeNameRequired : null);
    if (name.isEmpty) return;
    if (!OnlineStore.isValidSlug(slug)) {
      setState(() => _slugState = _SlugState.invalid);
      return;
    }
    if (inside == null || outside == null) {
      _snack(strings.storeSaveFailed, error: true);
      return;
    }
    if (!_cod && !_bkash && !_nagad) {
      _snack(strings.storePaymentRequired, error: true);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final saved = await _service.save(
        OnlineStore(
          userId: userId,
          slug: slug,
          name: name,
          description: _description.text,
          phone: _phone.text,
          address: _address.text,
          facebookUrl: _facebook.text,
          logoUrl: _logoUrl,
          coverUrl: _coverUrl,
          deliveryInsideDhaka: inside,
          deliveryOutsideDhaka: outside,
          codEnabled: _cod,
          bkashEnabled: _bkash,
          nagadEnabled: _nagad,
          isLive: _isLive,
        ),
      );
      for (final old in [_savedLogoUrl, _savedCoverUrl]) {
        if (old != null && old != saved.logoUrl && old != saved.coverUrl) {
          _service.deleteImage(old);
        }
      }
      _savedLogoUrl = saved.logoUrl;
      _savedCoverUrl = saved.coverUrl;
      if (!mounted) return;
      _snack(strings.storeSaved);
      Navigator.pop(context, true);
    } on SlugTakenException {
      if (mounted) {
        setState(() => _slugState = _SlugState.taken);
        _snack(strings.storeLinkTaken, error: true);
      }
    } catch (e) {
      debugPrint('StoreSettings: save failed: $e');
      if (mounted) _snack(strings.storeSaveFailed, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showHelp() {
    final strings = _strings;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(strings.paymentQrHelpTitle, style: _heading(18)),
              const SizedBox(height: 12),
              Text(
                strings.storeHelpBody,
                style: _body().copyWith(height: 1.6),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _snack(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? ColorPalette.red600 : ColorPalette.gray900,
        content: Row(
          children: [
            Icon(
              error ? Icons.error_outline : Icons.check_circle,
              size: 18,
              color: error ? Colors.white : const Color(0xFF4ADE80),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(message, style: _body(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  // ---- UI ----

  @override
  Widget build(BuildContext context) {
    final strings = _strings;
    return Scaffold(
      backgroundColor: _pageBg,
      appBar: AppBar(
        backgroundColor: ColorPalette.appBarStart,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        iconTheme: const IconThemeData(color: Colors.black),
        title: Text(
          strings.storeSettings,
          style: _heading(20, color: Colors.black),
        ),
        actions: [
          IconButton(
            tooltip: strings.paymentQrHelpTitle,
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: _showHelp,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadFailed
              ? _loadError(strings)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    _branding(strings),
                    const SizedBox(height: 16),
                    _detailsCard(strings),
                    const SizedBox(height: 16),
                    _deliveryCard(strings),
                    const SizedBox(height: 16),
                    _paymentCard(strings),
                    const SizedBox(height: 16),
                    _liveCard(strings),
                  ],
                ),
      bottomNavigationBar: _loading || _loadFailed ? null : _bottomBar(strings),
    );
  }

  Widget _loadError(AppStrings strings) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 48,
                color: ColorPalette.gray400,
              ),
              const SizedBox(height: 12),
              Text(
                strings.storeLoadFailed,
                textAlign: TextAlign.center,
                style: _body(fontSize: 15),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(strings.retry, style: _heading(15)),
              ),
            ],
          ),
        ),
      );

  BoxDecoration _card() => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      );

  Widget _branding(AppStrings strings) {
    const coverHeight = 144.0;
    const logoSize = 80.0;
    return SizedBox(
      height: coverHeight + logoSize / 2,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: coverHeight,
            child: Semantics(
              button: true,
              label: strings.storeChangeCover,
              child: Material(
                color: _accentTint.withValues(alpha: 0.4),
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: _accent.withValues(alpha: 0.4)),
                ),
                child: InkWell(
                  onTap: () => _pickImage(cover: true),
                  child: _coverContent(strings),
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            top: coverHeight - logoSize / 2,
            child: _logo(strings, logoSize),
          ),
        ],
      ),
    );
  }

  Widget _coverContent(AppStrings strings) {
    final prompt = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 4)],
          ),
          child: const Icon(Icons.photo_camera_outlined, color: _accent),
        ),
        const SizedBox(height: 6),
        Text(
          strings.storeChangeCover,
          style: _body(
            fontSize: 12,
            weight: FontWeight.w600,
            color: _accent,
          ),
        ),
      ],
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_coverUrl != null)
          CachedNetworkImage(
            imageUrl: _coverUrl!,
            fit: BoxFit.cover,
            placeholder: (_, __) => const SizedBox.shrink(),
            errorWidget: (_, __, ___) => prompt,
          )
        else
          prompt,
        if (_coverUrl != null && !_uploadingCover)
          Positioned(
            right: 8,
            top: 8,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                color: Colors.black54,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.photo_camera_outlined,
                size: 18,
                color: Colors.white,
              ),
            ),
          ),
        if (_uploadingCover)
          const ColoredBox(
            color: Colors.black26,
            child: Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
          ),
      ],
    );
  }

  Widget _logo(AppStrings strings, double size) {
    return Semantics(
      button: true,
      label: strings.storeChangeLogo,
      child: GestureDetector(
        onTap: () => _pickImage(cover: false),
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: ColorPalette.gray100,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: const [
                    BoxShadow(color: Color(0x22000000), blurRadius: 6),
                  ],
                ),
                child: ClipOval(
                  child: _uploadingLogo
                      ? const Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : _logoUrl != null
                          ? CachedNetworkImage(
                              imageUrl: _logoUrl!,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) => const Icon(
                                Icons.storefront_outlined,
                                size: 32,
                                color: ColorPalette.gray500,
                              ),
                            )
                          : const Icon(
                              Icons.storefront_outlined,
                              size: 32,
                              color: ColorPalette.gray500,
                            ),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: _accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(
                    Icons.photo_camera,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text, {Color color = ColorPalette.gray700}) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          style: _body(fontSize: 13, weight: FontWeight.w600, color: color),
        ),
      );

  InputDecoration _input({String? hint, String? error, Widget? prefix}) =>
      InputDecoration(
        hintText: hint,
        hintStyle: _body(fontSize: 15, color: ColorPalette.gray400),
        errorText: error,
        prefixIcon: prefix,
        prefixIconConstraints: const BoxConstraints(minWidth: 32),
        isDense: true,
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: ColorPalette.gray300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: ColorPalette.gray300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _accent, width: 1.5),
        ),
      );

  Widget _field(
    String label,
    TextEditingController controller, {
    String? hint,
    String? error,
    int maxLines = 1,
    int maxLength = 120,
    TextInputType? keyboard,
    ValueChanged<String>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label(label),
        TextField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboard,
          onChanged: onChanged,
          style: _body(fontSize: 15, color: ColorPalette.gray900),
          inputFormatters: [LengthLimitingTextInputFormatter(maxLength)],
          decoration: _input(hint: hint, error: error),
        ),
      ],
    );
  }

  Widget _detailsCard(AppStrings strings) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field(
            strings.storeName,
            _name,
            error: _nameError,
            maxLength: 80,
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
          ),
          const SizedBox(height: 16),
          _slugField(strings),
          const SizedBox(height: 16),
          _field(
            strings.storeDescription,
            _description,
            hint: strings.storeDescriptionHint,
            maxLines: 3,
            maxLength: 500,
          ),
          const SizedBox(height: 16),
          _field(
            strings.storeMobile,
            _phone,
            hint: '01XXXXXXXXX',
            maxLength: 20,
            keyboard: TextInputType.phone,
          ),
          const SizedBox(height: 16),
          _field(strings.storeAddress, _address, maxLength: 200),
          const SizedBox(height: 16),
          _field(
            strings.storeFacebook,
            _facebook,
            hint: 'facebook.com/yourpage',
            maxLength: 200,
            keyboard: TextInputType.url,
          ),
        ],
      ),
    );
  }

  Widget _slugField(AppStrings strings) {
    Widget status;
    String? message;
    Color messageColor = ColorPalette.red600;
    switch (_slugState) {
      case _SlugState.checking:
        status = const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        );
        break;
      case _SlugState.available:
        status = Icon(
          Icons.check_circle,
          color: _ok,
          semanticLabel: strings.storeLinkAvailable,
        );
        break;
      case _SlugState.taken:
        status = const Icon(Icons.cancel, color: ColorPalette.red600);
        message = strings.storeLinkTaken;
        break;
      case _SlugState.invalid:
        status = const Icon(Icons.cancel, color: ColorPalette.red600);
        message = strings.storeLinkInvalid;
        break;
      case _SlugState.error:
        status = const Icon(
          Icons.wifi_off_rounded,
          color: ColorPalette.gray500,
        );
        message = strings.storeLinkCheckFailed;
        messageColor = ColorPalette.gray600;
        break;
    }
    final hasError =
        _slugState == _SlugState.taken || _slugState == _SlugState.invalid;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label(strings.storeLink),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: hasError ? ColorPalette.red600 : ColorPalette.gray300,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _slug,
                  onChanged: _onSlugChanged,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: _body(fontSize: 15, color: ColorPalette.gray900),
                  inputFormatters: [
                    _LowerCaseFormatter(),
                    FilteringTextInputFormatter.allow(RegExp('[a-z0-9-]')),
                    LengthLimitingTextInputFormatter(30),
                  ],
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                decoration: const BoxDecoration(
                  color: ColorPalette.canvas,
                  border: Border(left: BorderSide(color: ColorPalette.gray300)),
                ),
                child: Text(
                  '.$kOnlineStoreDomain',
                  style: _body(fontSize: 12, color: ColorPalette.gray600),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: status,
              ),
            ],
          ),
        ),
        if (message != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              message,
              style: _body(fontSize: 12, color: messageColor),
            ),
          ),
      ],
    );
  }

  Widget _amountField(String label, TextEditingController controller) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label(label, color: ColorPalette.gray600),
        TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: _body(fontSize: 15, color: ColorPalette.gray900),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[0-9০-৯.]')),
            LengthLimitingTextInputFormatter(8),
          ],
          decoration: _input(
            prefix: Padding(
              padding: const EdgeInsets.only(left: 12, right: 4),
              child: Text(
                '৳',
                style: _body(fontSize: 15, color: ColorPalette.gray600),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _deliveryCard(AppStrings strings) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(strings.storeDeliveryCharge, style: _heading(16)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _amountField(strings.storeInsideDhaka, _inside)),
              const SizedBox(width: 12),
              Expanded(
                child: _amountField(strings.storeOutsideDhaka, _outside),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _switchRow(
    String label,
    bool value,
    ValueChanged<bool> onChanged, {
    bool heading = false,
  }) {
    return SwitchListTile.adaptive(
      value: value,
      onChanged: onChanged,
      activeTrackColor: _accent,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      title: Text(
        label,
        style: heading
            ? _heading(16)
            : _body(fontSize: 15, color: ColorPalette.gray900),
      ),
    );
  }

  Widget _paymentCard(AppStrings strings) {
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(strings.storePaymentMethods, style: _heading(16)),
          ),
          _switchRow(strings.storeCod, _cod, (v) => setState(() => _cod = v)),
          const Divider(height: 1, color: _border),
          _switchRow(
            strings.bkash,
            _bkash,
            (v) => setState(() => _bkash = v),
          ),
          const Divider(height: 1, color: _border),
          _switchRow(
            strings.nagad,
            _nagad,
            (v) => setState(() => _nagad = v),
          ),
        ],
      ),
    );
  }

  Widget _liveCard(AppStrings strings) {
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: _border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: _switchRow(
          strings.storeKeepLive,
          _isLive,
          (v) => setState(() => _isLive = v),
          heading: true,
        ),
      ),
    );
  }

  Widget _bottomBar(AppStrings strings) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: FilledButton(
            onPressed: _canSave ? _save : null,
            style: FilledButton.styleFrom(
              backgroundColor: _accent,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    strings.storeSave,
                    style: _heading(16, color: Colors.white),
                  ),
          ),
        ),
      ),
    );
  }
}

class _LowerCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) =>
      newValue.copyWith(text: newValue.text.toLowerCase());
}

TextStyle _heading(double size, {Color color = ColorPalette.gray900}) =>
    GoogleFonts.hindSiliguri(
      fontSize: size,
      fontWeight: FontWeight.w600,
      color: color,
      height: 1.25,
    );

TextStyle _body({
  double fontSize = 14,
  FontWeight weight = FontWeight.w400,
  Color color = ColorPalette.gray700,
}) =>
    GoogleFonts.notoSansBengali(
      fontSize: fontSize,
      fontWeight: weight,
      color: color,
      height: 1.3,
    );
