import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/payment_qr.dart';
import 'package:wavezly/services/app_lock_service.dart';
import 'package:wavezly/services/payment_qr_service.dart';
import 'package:wavezly/utils/color_palette.dart';

const Color _pageBg = ColorPalette.canvas;
const Color _border = ColorPalette.gray200;
const Color _accent = ColorPalette.blue600;
const Color _accentTint = Color(0xFFDBE1FF);

/// বিকাশ/নগদ কিউ আর: the shop sets up its bKash, Nagad and Rocket accounts,
/// uploads its own QR image or generates one from the number, previews and
/// shares it, and picks whether it prints on receipts / shows on the online
/// shop. Saved in the synced `payment_qr` table.
class PaymentQrScreen extends StatefulWidget {
  const PaymentQrScreen({super.key});

  /// Normalizes a mobile number (Bangla digits, spaces, dashes, +88) to
  /// 01XXXXXXXXX; null when invalid.
  static String? normalizeNumber(String input) =>
      PaymentQr.normalizeNumber(input, PaymentProvider.bkash);

  @override
  State<PaymentQrScreen> createState() => _PaymentQrScreenState();
}

/// Unsaved edits of one provider's tab.
class _Draft {
  _Draft(this.qr, {required this.isNew})
      : number = TextEditingController(text: qr.accountNumber),
        name = TextEditingController(text: qr.accountName ?? '');

  PaymentQr qr;
  bool isNew;

  /// The image URL as last saved, to clean up replaced uploads.
  String? get savedImageUrl => _savedImageUrl;
  String? _savedImageUrl;

  final TextEditingController number;
  final TextEditingController name;
  String? error;

  void dispose() {
    number.dispose();
    name.dispose();
  }
}

class _PaymentQrScreenState extends State<PaymentQrScreen> {
  final PaymentQrService _service = PaymentQrService();
  final GlobalKey _previewKey = GlobalKey();
  final Map<PaymentProvider, _Draft> _drafts = {};
  PaymentProvider _selected = PaymentProvider.bkash;
  bool _loading = true;
  bool _saving = false;
  bool _uploading = false;

  AppStrings get _strings => AppStrings.of(context);
  _Draft get _draft => _drafts[_selected]!;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final d in _drafts.values) {
      d.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    Map<PaymentProvider, PaymentQr> saved = {};
    try {
      saved = await _service.load();
    } catch (e) {
      debugPrint('PaymentQr: load failed: $e');
    }
    if (!mounted) return;
    setState(() {
      for (final provider in PaymentProvider.values) {
        final row = saved[provider];
        final draft = _Draft(row ?? _service.draft(provider), isNew: row == null)
          .._savedImageUrl = row?.qrImageUrl;
        draft.number.addListener(_onTextChanged);
        draft.name.addListener(_onTextChanged);
        _drafts[provider] = draft;
      }
      _loading = false;
    });
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  String _labelOf(PaymentProvider provider) {
    final s = _strings;
    switch (provider) {
      case PaymentProvider.bkash:
        return s.bkash;
      case PaymentProvider.nagad:
        return s.nagad;
      case PaymentProvider.rocket:
        return s.rocket;
    }
  }

  /// Digits typed so far (Bangla digits converted), for the live preview.
  String _typedDigits(String raw) {
    const bangla = '০১২৩৪৫৬৭৮৯';
    return raw
        .split('')
        .map((c) {
          final i = bangla.indexOf(c);
          return i >= 0 ? '$i' : c;
        })
        .join()
        .replaceAll(RegExp(r'[^0-9]'), '');
  }

  // ---- Actions ----

  Future<void> _pickImage() async {
    if (_uploading) return;
    final provider = _selected;
    final draft = _draft;
    final picked = await AppLockService.instance.runWithoutLock(
      () => ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        imageQuality: 85,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      final url = await _service.uploadImage(provider, File(picked.path));
      final previous = draft.qr.qrImageUrl;
      if (previous != null && previous != draft.savedImageUrl) {
        _service.deleteImage(previous);
      }
      if (!mounted) return;
      setState(() => draft.qr = draft.qr.copyWith(qrImageUrl: url));
    } catch (e) {
      debugPrint('PaymentQr: upload failed: $e');
      if (mounted) _snack(_strings.paymentUploadFailed, error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _useGeneratedQr() {
    final draft = _draft;
    final previous = draft.qr.qrImageUrl;
    if (previous != null && previous != draft.savedImageUrl) {
      _service.deleteImage(previous);
    }
    setState(() => draft.qr = draft.qr.copyWith(clearQrImage: true));
  }

  Future<void> _save() async {
    if (_saving) return;
    final strings = _strings;
    final draft = _draft;
    final provider = _selected;
    final number = PaymentQr.normalizeNumber(draft.number.text, provider);
    if (number == null) {
      setState(() => draft.error = provider == PaymentProvider.rocket
          ? strings.paymentRocketNumberInvalid
          : strings.paymentNumberInvalid);
      return;
    }
    final name = draft.name.text.trim();
    setState(() {
      draft.error = null;
      _saving = true;
    });
    try {
      final saved = await _service.save(
        draft.qr.copyWith(accountNumber: number).withName(name),
        isNew: draft.isNew,
      );
      final oldImage = draft.savedImageUrl;
      if (oldImage != null && oldImage != saved.qrImageUrl) {
        _service.deleteImage(oldImage);
      }
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      setState(() {
        draft.qr = saved;
        draft.isNew = false;
        draft._savedImageUrl = saved.qrImageUrl;
        draft.number.text = number;
      });
      _snack(strings.saved);
    } catch (e) {
      debugPrint('PaymentQr: save failed: $e');
      if (mounted) _snack(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _share() async {
    final strings = _strings;
    final draft = _draft;
    final digits = _typedDigits(draft.number.text);
    if (digits.isEmpty && !draft.qr.hasUploadedImage) {
      _snack(strings.paymentSaveFirst, error: true);
      return;
    }
    try {
      final boundary = _previewKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (bytes == null) return;
      final dir = await getTemporaryDirectory();
      final file = File(p.join(dir.path, '${_selected.key}_qr_$digits.png'));
      await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
      final type = draft.qr.accountType == PaymentAccountType.merchant
          ? strings.paymentMerchant
          : strings.paymentPersonal;
      await AppLockService.instance.runWithoutLock(
        () => SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path, mimeType: 'image/png')],
            text: '${_labelOf(_selected)} ($type): $digits',
          ),
        ),
      );
    } catch (e) {
      debugPrint('PaymentQr: share failed: $e');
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
              Text(strings.paymentQrHelpBody,
                  style: _body(color: ColorPalette.gray700).copyWith(height: 1.6)),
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
        backgroundColor: error ? ColorPalette.red600 : ColorPalette.emerald600,
        content: Text(message, style: _body(color: Colors.white)),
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
          strings.bkashNagadQr,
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
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                _providerTabs(),
                const SizedBox(height: 16),
                _formCard(strings),
                const SizedBox(height: 16),
                _previewCard(strings),
                const SizedBox(height: 16),
                _togglesCard(strings),
              ],
            ),
      bottomNavigationBar: _loading ? null : _bottomBar(strings),
    );
  }

  BoxDecoration _card() => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      );

  Widget _dot(PaymentProvider provider, {double size = 10}) => Container(
        width: size,
        height: size,
        decoration:
            BoxDecoration(color: provider.dotColor, shape: BoxShape.circle),
      );

  Widget _providerTabs() {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: _card(),
      child: Row(
        children: [
          for (final provider in PaymentProvider.values)
            Expanded(
              child: Semantics(
                selected: provider == _selected,
                button: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    FocusScope.of(context).unfocus();
                    setState(() => _selected = provider);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: provider == _selected
                          ? _accentTint
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: provider == _selected
                            ? _accent.withValues(alpha: 0.4)
                            : Colors.transparent,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _dot(provider),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            _labelOf(provider),
                            overflow: TextOverflow.ellipsis,
                            style: _heading(
                              16,
                              color: provider == _selected
                                  ? _accent
                                  : ColorPalette.gray700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: _body(fontSize: 13, weight: FontWeight.w600,
              color: ColorPalette.gray700),
        ),
      );

  InputDecoration _input({String? hint, String? error}) => InputDecoration(
        hintText: hint,
        hintStyle: _body(fontSize: 16, color: ColorPalette.gray400),
        errorText: error,
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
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

  Widget _typeChip(String type, String label) {
    final draft = _draft;
    final selected = draft.qr.accountType == type;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () =>
          setState(() => draft.qr = draft.qr.copyWith(accountType: type)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? _accentTint : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: selected ? _accent : ColorPalette.gray300,
              width: selected ? 1.5 : 1),
        ),
        child: Text(
          label,
          style: _heading(15, color: selected ? _accent : ColorPalette.gray700),
        ),
      ),
    );
  }

  Widget _formCard(AppStrings strings) {
    final draft = _draft;
    final hasImage = draft.qr.hasUploadedImage;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _label(strings.paymentAccountType),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _typeChip(PaymentAccountType.personal, strings.paymentPersonal),
              _typeChip(PaymentAccountType.merchant, strings.paymentMerchant),
            ],
          ),
          const SizedBox(height: 16),
          _label(strings.paymentAccountNumber),
          TextField(
            key: ValueKey('number_${_selected.key}'),
            controller: draft.number,
            keyboardType: TextInputType.phone,
            style: _body(fontSize: 17, color: ColorPalette.gray900),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9০-৯+ -]')),
              LengthLimitingTextInputFormatter(17),
            ],
            onChanged: (_) {
              if (draft.error != null) setState(() => draft.error = null);
            },
            decoration: _input(
              hint: _selected == PaymentProvider.rocket
                  ? '01XXXXXXXXXX'
                  : '01XXXXXXXXX',
              error: draft.error,
            ),
          ),
          const SizedBox(height: 16),
          _label(strings.paymentAccountName),
          TextField(
            key: ValueKey('name_${_selected.key}'),
            controller: draft.name,
            textCapitalization: TextCapitalization.words,
            style: _body(fontSize: 17, color: ColorPalette.gray900),
            inputFormatters: [LengthLimitingTextInputFormatter(60)],
            decoration: _input(hint: strings.paymentAccountNameHint),
          ),
          const SizedBox(height: 16),
          if (_uploading)
            OutlinedButton.icon(
              onPressed: null,
              style: _outlinedStyle(),
              icon: const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              label: Text(strings.paymentUploading,
                  style: _heading(15, color: ColorPalette.gray500)),
            )
          else if (!hasImage)
            OutlinedButton.icon(
              onPressed: _pickImage,
              style: _outlinedStyle(),
              icon: const Icon(Icons.upload_rounded, color: _accent),
              label: Text(strings.paymentUploadQr,
                  style: _heading(15, color: ColorPalette.gray900)),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickImage,
                    style: _outlinedStyle(),
                    icon: const Icon(Icons.image_outlined, color: _accent),
                    label: Text(strings.paymentChangeQrImage,
                        style: _heading(14, color: ColorPalette.gray900)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _useGeneratedQr,
                    style: _outlinedStyle(),
                    icon: const Icon(Icons.qr_code_2_rounded, color: _accent),
                    label: Text(strings.paymentUseAutoQr,
                        overflow: TextOverflow.ellipsis,
                        style: _heading(14, color: ColorPalette.gray900)),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  ButtonStyle _outlinedStyle() => OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        side: const BorderSide(color: ColorPalette.gray300),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      );

  Widget _previewCard(AppStrings strings) {
    final draft = _draft;
    final digits = _typedDigits(draft.number.text);
    final name = draft.name.text.trim();
    final imageUrl = draft.qr.qrImageUrl;

    Widget qr;
    if (draft.qr.hasUploadedImage) {
      qr = Image.network(
        imageUrl!,
        fit: BoxFit.contain,
        loadingBuilder: (context, child, progress) => progress == null
            ? child
            : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        errorBuilder: (context, _, __) => const Icon(
            Icons.broken_image_outlined,
            size: 56,
            color: ColorPalette.gray300),
      );
    } else if (digits.isNotEmpty) {
      qr = QrImageView(
        data: digits,
        version: QrVersions.auto,
        padding: EdgeInsets.zero,
        backgroundColor: Colors.white,
        eyeStyle: const QrEyeStyle(
            eyeShape: QrEyeShape.square, color: ColorPalette.gray900),
        dataModuleStyle: const QrDataModuleStyle(
            dataModuleShape: QrDataModuleShape.square,
            color: ColorPalette.gray900),
      );
    } else {
      qr = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.qr_code_2_rounded,
              size: 64, color: ColorPalette.gray300),
          const SizedBox(height: 8),
          Text(strings.paymentQrPlaceholder,
              textAlign: TextAlign.center,
              style: _body(fontSize: 12, color: ColorPalette.gray500)),
        ],
      );
    }

    return RepaintBoundary(
      key: _previewKey,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
        decoration: _card(),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _dot(_selected, size: 12),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    name.isNotEmpty ? name : _labelOf(_selected),
                    textAlign: TextAlign.center,
                    style: _heading(20, color: ColorPalette.gray900),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              width: 180,
              height: 180,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: ColorPalette.gray300),
              ),
              child: qr,
            ),
            if (digits.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                PaymentQr.formatNumber(digits),
                style: GoogleFonts.notoSans(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                  color: ColorPalette.gray900,
                ),
              ),
            ],
            const SizedBox(height: 6),
            Text(strings.paymentScanToPay,
                style: _body(fontSize: 12, color: ColorPalette.gray600)),
          ],
        ),
      ),
    );
  }

  Widget _togglesCard(AppStrings strings) {
    final draft = _draft;
    Widget row(String label, bool value, ValueChanged<bool> onChanged) =>
        SwitchListTile.adaptive(
          value: value,
          onChanged: onChanged,
          activeTrackColor: _accent,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          title: Text(label,
              style: _body(fontSize: 15, color: ColorPalette.gray900)),
        );
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: _border),
      ),
      child: Column(
        children: [
          row(strings.paymentPrintOnReceipt, draft.qr.printOnReceipt,
              (v) => setState(() =>
                  draft.qr = draft.qr.copyWith(printOnReceipt: v))),
          const Divider(height: 1, color: _border),
          row(strings.paymentShowOnline, draft.qr.showOnline,
              (v) => setState(
                  () => draft.qr = draft.qr.copyWith(showOnline: v))),
        ],
      ),
    );
  }

  Widget _bottomBar(AppStrings strings) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _share,
                  style: _outlinedStyle(),
                  icon: const Icon(Icons.share_outlined,
                      color: ColorPalette.gray900),
                  label: Text(strings.share,
                      style: _heading(16, color: ColorPalette.gray900)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _saving || _uploading ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: _accent,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : Text(strings.save,
                          style: _heading(16, color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on PaymentQr {
  /// copyWith cannot clear a nullable field; this sets the name, null when
  /// blank.
  PaymentQr withName(String name) => PaymentQr(
        id: id,
        userId: userId,
        provider: provider,
        accountType: accountType,
        accountNumber: accountNumber,
        accountName: name.isEmpty ? null : name,
        qrImageUrl: qrImageUrl,
        printOnReceipt: printOnReceipt,
        showOnline: showOnline,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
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
