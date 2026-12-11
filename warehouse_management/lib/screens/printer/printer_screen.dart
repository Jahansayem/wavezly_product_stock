import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/functions/toast.dart';
import 'package:wavezly/services/payment_qr_service.dart';
import 'package:wavezly/services/printer_settings.dart';
import 'package:wavezly/services/receipt_printer.dart';
import 'package:wavezly/services/receipt_renderer.dart';
import 'package:wavezly/utils/color_palette.dart';

/// প্রিন্টার: connect a Bluetooth thermal printer and set up receipts.
class PrinterScreen extends StatefulWidget {
  const PrinterScreen({super.key});

  @override
  State<PrinterScreen> createState() => _PrinterScreenState();
}

class _PrinterScreenState extends State<PrinterScreen> {
  static const Color _accent = ColorPalette.blue600;
  static const Color _danger = Color(0xFFDC2626);

  final ReceiptPrinter _printer = ReceiptPrinter.instance;
  late final TextEditingController _footerController;
  Timer? _footerDebounce;

  List<PrinterDevice> _devices = [];
  bool _scanning = false;
  String? _connectingMac;
  bool _testPrinting = false;

  ReceiptShopInfo _shop = const ReceiptShopInfo(name: 'আমার দোকান');
  ui.Image? _preview;
  int _previewToken = 0;
  List<ReceiptPaymentQr> _paymentQrs = const [];

  @override
  void initState() {
    super.initState();
    _footerController =
        TextEditingController(text: PrinterSettings.footerText.value);
    PrinterSettings.layoutListenable.addListener(_renderPreview);
    _renderPreview();
    _init();
  }

  Future<void> _init() async {
    ReceiptShopInfo.load().then((shop) {
      if (!mounted) return;
      setState(() => _shop = shop);
      _renderPreview();
    });
    PaymentQrService().receiptQrs().then((qrs) {
      if (!mounted) {
        for (final q in qrs) {
          q.image?.dispose();
        }
        return;
      }
      _paymentQrs = qrs;
      _renderPreview();
    });
    await _printer.ensureConnected();
    await _scan();
  }

  @override
  void dispose() {
    PrinterSettings.layoutListenable.removeListener(_renderPreview);
    _footerDebounce?.cancel();
    _footerController.dispose();
    _preview?.dispose();
    for (final q in _paymentQrs) {
      q.image?.dispose();
    }
    super.dispose();
  }

  Future<void> _renderPreview() async {
    final token = ++_previewToken;
    final image = await ReceiptRenderer.render(
      ReceiptData.sample(_shop, paymentQrs: _paymentQrs),
      _printer.currentLayout(),
    );
    if (!mounted || token != _previewToken) {
      image.dispose();
      return;
    }
    final old = _preview;
    setState(() => _preview = image);
    old?.dispose();
  }

  Future<void> _scan() async {
    if (_scanning) return;
    setState(() => _scanning = true);
    try {
      final devices = await _printer.scanPaired();
      if (mounted) setState(() => _devices = devices);
    } catch (_) {
      showTextToast('ডিভাইস খোঁজা যায়নি');
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _connect(PrinterDevice device) async {
    setState(() => _connectingMac = device.mac);
    final ok = await _printer.connect(device);
    if (!mounted) return;
    setState(() => _connectingMac = null);
    showTextToast(ok ? '${device.name} সংযুক্ত হয়েছে' : 'সংযোগ ব্যর্থ হয়েছে');
  }

  Future<void> _testPrint() async {
    setState(() => _testPrinting = true);
    await _printer.printTest();
    if (mounted) setState(() => _testPrinting = false);
  }

  Future<void> _addPrinter() async {
    await _printer.openBluetoothSettings();
    showTextToast('প্রিন্টার পেয়ার করে ফিরে আসুন');
  }

  void _onFooterChanged(String value) {
    _footerDebounce?.cancel();
    _footerDebounce = Timer(const Duration(milliseconds: 400), () {
      PrinterSettings.setFooterText(value);
    });
  }

  void _showHelp() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('প্রিন্টার সাহায্য',
            style: GoogleFonts.notoSansBengali(fontWeight: FontWeight.w700)),
        content: Text(
          '১. প্রিন্টার চালু করুন এবং ফোনের ব্লুটুথ সেটিংস থেকে পেয়ার করুন।\n'
          '২. "কাছাকাছি ডিভাইস" তালিকা থেকে প্রিন্টারটি যুক্ত করুন।\n'
          '৩. টেস্ট প্রিন্ট দিয়ে যাচাই করুন।\n'
          '৪. প্রিন্টারের কাগজের মাপ (৫৮ বা ৮০ মিমি) ঠিক করুন।',
          style: GoogleFonts.notoSansBengali(height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('ঠিক আছে', style: GoogleFonts.notoSansBengali()),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: HkAppBar(
        title: 'প্রিন্টার',
        actions: [
          HkIconButton(
            icon: Icons.help_outline,
            filled: true,
            tooltip: AppStrings.maybeOf(context).hkHelp,
            onPressed: _showHelp,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
            HkSpace.screenMargin, 16, HkSpace.screenMargin, 24),
        children: [
          _buildConnectedCard(),
          const SizedBox(height: 16),
          _buildSettingsCard(),
          const SizedBox(height: 16),
          _buildPreviewCard(),
          const SizedBox(height: 16),
          _buildDevicesCard(),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _addPrinter,
              icon: const Icon(Icons.add),
              label: Text('প্রিন্টার যোগ করুন',
                  style: GoogleFonts.notoSansBengali(
                      fontSize: 16, fontWeight: FontWeight.w700)),
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---- Sections ----

  Widget _buildConnectedCard() {
    return ValueListenableBuilder<PrinterDevice?>(
      valueListenable: _printer.connected,
      builder: (context, device, _) {
        return _SectionCard(
          title: 'সংযুক্ত প্রিন্টার',
          trailing: device == null
              ? _Badge(label: 'নিষ্ক্রিয়', color: ColorPalette.gray500)
              : const _Badge(label: 'সক্রিয়', color: _accent),
          child: device == null
              ? _buildNoPrinter()
              : Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: ColorPalette.canvas,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: ColorPalette.gray200),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: ColorPalette.blue100,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.print, color: _accent),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(device.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.notoSansBengali(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: ColorPalette.gray900)),
                                ValueListenableBuilder<int>(
                                  valueListenable: PrinterSettings.paperMm,
                                  builder: (context, mm, _) => Row(
                                    children: [
                                      const Icon(Icons.bluetooth,
                                          size: 14,
                                          color: ColorPalette.gray500),
                                      Text(' ব্লুটুথ • ${mm}mm',
                                          style: GoogleFonts.notoSansBengali(
                                              fontSize: 13,
                                              color: ColorPalette.gray500)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const _Badge(
                              label: 'সংযুক্ত', color: _accent, outlined: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _OutlineButton(
                            icon: Icons.print_outlined,
                            label: 'টেস্ট প্রিন্ট',
                            color: ColorPalette.gray800,
                            loading: _testPrinting,
                            onPressed: _testPrinting ? null : _testPrint,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _OutlineButton(
                            icon: Icons.link_off,
                            label: 'সংযোগ বিচ্ছিন্ন',
                            color: _danger,
                            onPressed: () => _printer.disconnect(),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
        );
      },
    );
  }

  Widget _buildNoPrinter() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ColorPalette.canvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColorPalette.gray200),
      ),
      child: Row(
        children: [
          const Icon(Icons.print_disabled_outlined,
              color: ColorPalette.gray400, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'কোনো প্রিন্টার সংযুক্ত নেই। নিচের তালিকা থেকে একটি প্রিন্টার যুক্ত করুন।',
              style: GoogleFonts.notoSansBengali(
                  fontSize: 13, color: ColorPalette.gray600, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsCard() {
    return _SectionCard(
      title: 'প্রিন্ট সেটিংস',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('কাগজের মাপ',
              style: GoogleFonts.notoSansBengali(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: ColorPalette.gray700)),
          const SizedBox(height: 8),
          ValueListenableBuilder<int>(
            valueListenable: PrinterSettings.paperMm,
            builder: (context, mm, _) => Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: ColorPalette.gray100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ColorPalette.gray200),
              ),
              child: Row(
                children: PrinterSettings.allowedPaperSizes.map((size) {
                  final selected = size == mm;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => PrinterSettings.setPaperMm(size),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected ? _accent : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text('${size}mm',
                            style: GoogleFonts.notoSansBengali(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: selected
                                    ? Colors.white
                                    : ColorPalette.gray700)),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _SettingSwitch(
            notifier: PrinterSettings.autoPrintAfterSale,
            title: 'বিক্রির পর অটো প্রিন্ট',
            subtitle: 'লেনদেন সম্পন্ন হলেই রিসিপ্ট প্রিন্ট হবে',
            onChanged: PrinterSettings.setAutoPrintAfterSale,
          ),
          const Divider(height: 1, color: ColorPalette.gray100),
          _SettingSwitch(
            notifier: PrinterSettings.showLogo,
            title: 'রিসিপ্টে লোগো দেখান',
            subtitle: 'দোকানের নামের উপরে লোগো যুক্ত থাকবে',
            onChanged: PrinterSettings.setShowLogo,
          ),
          const Divider(height: 1, color: ColorPalette.gray100),
          _SettingSwitch(
            notifier: PrinterSettings.showQr,
            title: 'রিসিপ্টে QR কোড',
            subtitle: 'ডিজিটাল পেমেন্ট ও যাচাইয়ের জন্য',
            onChanged: PrinterSettings.setShowQr,
          ),
          const SizedBox(height: 12),
          Text('রিসিপ্টের নিচের লেখা',
              style: GoogleFonts.notoSansBengali(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: ColorPalette.gray700)),
          const SizedBox(height: 8),
          TextField(
            controller: _footerController,
            onChanged: _onFooterChanged,
            maxLength: 80,
            style: GoogleFonts.notoSansBengali(fontSize: 15),
            decoration: InputDecoration(
              counterText: '',
              hintText: PrinterSettings.defaultFooter,
              hintStyle: GoogleFonts.notoSansBengali(color: ColorPalette.gray400),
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
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewCard() {
    return ValueListenableBuilder<int>(
      valueListenable: PrinterSettings.paperMm,
      builder: (context, mm, _) => _SectionCard(
        title: 'রিসিপ্ট প্রিভিউ',
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: ColorPalette.gray100,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text('${mm}mm',
              style: GoogleFonts.notoSansBengali(
                  fontSize: 12, color: ColorPalette.gray600)),
        ),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: ColorPalette.canvas,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: ColorPalette.gray300),
          ),
          child: Center(
            child: _preview == null
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : ConstrainedBox(
                    // 80mm paper shows wider than 58mm, as on paper.
                    constraints: BoxConstraints(maxWidth: mm >= 80 ? 340 : 250),
                    child: AspectRatio(
                      aspectRatio: _preview!.width / _preview!.height,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.06),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: RawImage(
                          image: _preview,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildDevicesCard() {
    return _SectionCard(
      title: 'কাছাকাছি ডিভাইস',
      trailing: _scanning
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child:
                      CircularProgressIndicator(strokeWidth: 2, color: _accent),
                ),
                const SizedBox(width: 6),
                Text('খোঁজা হচ্ছে…',
                    style:
                        GoogleFonts.notoSansBengali(fontSize: 13, color: _accent)),
              ],
            )
          : InkWell(
              onTap: _scan,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.refresh, size: 16, color: _accent),
                    const SizedBox(width: 4),
                    Text('আবার খুঁজুন',
                        style: GoogleFonts.notoSansBengali(
                            fontSize: 13, color: _accent)),
                  ],
                ),
              ),
            ),
      child: ValueListenableBuilder<PrinterDevice?>(
        valueListenable: _printer.connected,
        builder: (context, connected, _) {
          if (_devices.isEmpty) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                _scanning
                    ? 'পেয়ার করা ডিভাইস খোঁজা হচ্ছে…'
                    : 'কোনো পেয়ার করা ডিভাইস পাওয়া যায়নি। ফোনের ব্লুটুথ সেটিংসে প্রিন্টার পেয়ার করুন।',
                style: GoogleFonts.notoSansBengali(
                    fontSize: 13, color: ColorPalette.gray500, height: 1.4),
              ),
            );
          }
          return Column(
            children: [
              for (int i = 0; i < _devices.length; i++) ...[
                if (i > 0)
                  const Divider(height: 1, color: ColorPalette.gray100),
                _DeviceRow(
                  device: _devices[i],
                  isConnected: connected?.mac == _devices[i].mac,
                  isConnecting: _connectingMac == _devices[i].mac,
                  onConnect: _connectingMac == null
                      ? () => _connect(_devices[i])
                      : null,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

// ---- Small widgets ----

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ColorPalette.gray200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title,
                    style: GoogleFonts.notoSansBengali(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: ColorPalette.gray900)),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(
      {required this.label, required this.color, this.outlined = false});

  final String label;
  final Color color;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: outlined ? Colors.white : color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: outlined ? Border.all(color: color.withOpacity(0.4)) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!outlined) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          Text(label,
              style: GoogleFonts.notoSansBengali(
                  fontSize: 12, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }
}

class _OutlineButton extends StatelessWidget {
  const _OutlineButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
    this.loading = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: loading
            ? SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: color),
              )
            : Icon(icon, size: 20),
        label: Text(label,
            style: GoogleFonts.notoSansBengali(
                fontSize: 15, fontWeight: FontWeight.w600)),
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: color.withOpacity(0.35)),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }
}

class _SettingSwitch extends StatelessWidget {
  const _SettingSwitch({
    required this.notifier,
    required this.title,
    required this.subtitle,
    required this.onChanged,
  });

  final ValueNotifier<bool> notifier;
  final String title;
  final String subtitle;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: notifier,
      builder: (context, value, _) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: GoogleFonts.notoSansBengali(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: ColorPalette.gray900)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: GoogleFonts.notoSansBengali(
                          fontSize: 12, color: ColorPalette.gray500)),
                ],
              ),
            ),
            Switch(
              value: value,
              onChanged: onChanged,
              activeColor: Colors.white,
              activeTrackColor: ColorPalette.blue600,
            ),
          ],
        ),
      ),
    );
  }
}

class _DeviceRow extends StatelessWidget {
  const _DeviceRow({
    required this.device,
    required this.isConnected,
    required this.isConnecting,
    required this.onConnect,
  });

  final PrinterDevice device;
  final bool isConnected;
  final bool isConnecting;
  final VoidCallback? onConnect;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: ColorPalette.gray100,
              borderRadius: BorderRadius.circular(10),
            ),
            child:
                const Icon(Icons.bluetooth_audio, color: ColorPalette.gray600),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(device.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.notoSansBengali(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: ColorPalette.gray900)),
                Text(device.mac,
                    style: GoogleFonts.robotoMono(
                        fontSize: 11, color: ColorPalette.gray500)),
              ],
            ),
          ),
          if (isConnected)
            const _Badge(
                label: 'সংযুক্ত', color: ColorPalette.blue600, outlined: true)
          else
            SizedBox(
              height: 36,
              child: TextButton(
                onPressed: onConnect,
                style: TextButton.styleFrom(
                  backgroundColor: ColorPalette.blue100,
                  foregroundColor: ColorPalette.blue600,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                child: isConnecting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text('যুক্ত করুন',
                        style: GoogleFonts.notoSansBengali(
                            fontSize: 14, fontWeight: FontWeight.w600)),
              ),
            ),
        ],
      ),
    );
  }
}
