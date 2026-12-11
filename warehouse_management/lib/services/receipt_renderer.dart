import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:wavezly/services/user_service.dart';
import 'package:wavezly/utils/number_formatter.dart';

/// One item row on a receipt.
class ReceiptLine {
  const ReceiptLine({required this.name, this.quantity, required this.amount});

  final String name;

  /// Shown after the name, e.g. "৩ × ৫০"; null to show the name alone.
  final String? quantity;
  final double amount;
}

/// A wallet QR (bKash/Nagad/Rocket) printed on a receipt so the customer
/// can pay by scanning it.
class ReceiptPaymentQr {
  const ReceiptPaymentQr({
    required this.providerLabel,
    required this.accountNumber,
    this.accountName,
    this.image,
  });

  /// Bangla wallet name, e.g. "বিকাশ".
  final String providerLabel;
  final String accountNumber;
  final String? accountName;

  /// The shop's uploaded QR image; null to draw a QR of [accountNumber].
  final ui.Image? image;
}

/// Shop details printed at the top of every receipt.
class ReceiptShopInfo {
  const ReceiptShopInfo(
      {required this.name, this.address, this.phone, this.logoUrl});

  final String name;
  final String? address;
  final String? phone;
  final String? logoUrl;

  /// "address • phone", or whichever of the two exists.
  String? get subtitle {
    final parts = [address, phone]
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.isEmpty ? null : parts.join(' • ');
  }

  static ReceiptShopInfo? _cached;
  static DateTime? _cachedAt;

  /// Loads the shop name and the owner's profile details, cached for 10 min.
  static Future<ReceiptShopInfo> load() async {
    final cached = _cached;
    if (cached != null &&
        _cachedAt != null &&
        DateTime.now().difference(_cachedAt!) < const Duration(minutes: 10)) {
      return cached;
    }
    final userService = UserService();
    String name = 'Halkhata';
    String? address;
    String? phone;
    String? logoUrl;
    try {
      name = await userService.getShopNameWithFallback();
    } catch (_) {}
    try {
      final profile = await userService.getCurrentUserProfile();
      address = profile?.address;
      phone = profile?.phone;
      logoUrl = profile?.avatarUrl;
    } catch (_) {}
    final info = ReceiptShopInfo(
        name: name, address: address, phone: phone, logoUrl: logoUrl);
    _cached = info;
    _cachedAt = DateTime.now();
    return info;
  }
}

/// Everything a printed receipt shows.
class ReceiptData {
  const ReceiptData({
    required this.shop,
    this.title,
    this.receiptNumber,
    required this.date,
    this.partyLabel,
    this.partyName,
    this.lines = const [],
    required this.total,
    this.paid,
    this.due,
    this.paymentMethod,
    this.note,
    this.qrPayload,
    this.paymentQrs = const [],
  });

  final ReceiptShopInfo shop;
  final String? title;
  final String? receiptNumber;
  final DateTime date;
  final String? partyLabel;
  final String? partyName;
  final List<ReceiptLine> lines;
  final double total;
  final double? paid;
  final double? due;
  final String? paymentMethod;
  final String? note;

  /// Encoded in the receipt QR code. Defaults to receipt number and total.
  final String? qrPayload;

  /// Wallet QRs printed after the totals (see PaymentQrService.receiptQrs).
  final List<ReceiptPaymentQr> paymentQrs;

  String get effectiveQrPayload =>
      qrPayload ??
      'HALKHATA|${receiptNumber ?? '-'}|${total.toStringAsFixed(2)}|'
          '${DateFormat('yyyy-MM-dd HH:mm').format(date)}';

  /// The sample receipt shown in the printer screen's preview.
  static ReceiptData sample(ReceiptShopInfo shop,
          {List<ReceiptPaymentQr> paymentQrs = const []}) =>
      ReceiptData(
        shop: shop,
        paymentQrs: paymentQrs,
        receiptNumber: 'S-0001',
        date: DateTime.now(),
        lines: const [
          ReceiptLine(name: 'চাল', quantity: '৫ কেজি', amount: 350),
          ReceiptLine(name: 'সয়াবিন তেল', quantity: '২ লি.', amount: 340),
          ReceiptLine(name: 'চিনি', quantity: '১ কেজি', amount: 135),
        ],
        total: 825,
      );
}

/// Layout options for drawing a receipt.
class ReceiptLayout {
  const ReceiptLayout({
    required this.paperMm,
    required this.showLogo,
    required this.showQr,
    required this.footer,
  });

  final int paperMm;
  final bool showLogo;
  final bool showQr;
  final String footer;

  /// Printable dots across the paper at 203 dpi.
  int get widthPx => paperMm >= 80 ? 576 : 384;
}

/// Draws receipts as bitmaps.
///
/// Thermal printers have no Bangla code page, so receipts are drawn with
/// Flutter's text engine and sent to the printer as a raster image. The
/// printer screen previews the very same bitmap.
class ReceiptRenderer {
  ReceiptRenderer._();

  static const String _fallbackLogoAsset =
      'assets/help_support/halkhata_logo.png';
  static final Map<String, ui.Image> _logoCache = {};

  /// Draws with Noto Sans Bengali when true; tests set it false to stay offline.
  static bool useGoogleFonts = true;

  static TextStyle _plain({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? height,
  }) =>
      TextStyle(
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: color,
          height: height);

  static String money(double amount) =>
      '${NumberFormatter.formatToBengali(amount, decimals: amount % 1 == 0 ? 0 : 2)}৳';

  /// Renders [data] into an image [layout.widthPx] wide.
  static Future<ui.Image> render(ReceiptData data, ReceiptLayout layout) async {
    if (useGoogleFonts) {
      try {
        await GoogleFonts.pendingFonts([GoogleFonts.notoSansBengali()])
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        // Offline on first run: the system Bangla font is used instead.
      }
    }
    final logo = layout.showLogo ? await _loadLogo(data.shop.logoUrl) : null;

    final width = layout.widthPx.toDouble();
    final scale = width / 384.0;
    final pad = 6.0 * scale;
    final contentWidth = width - pad * 2;
    final base = 22.0 * scale;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
        Rect.fromLTWH(0, 0, width, 20000), Paint()..color = Colors.white);

    double y = pad;

    TextStyle style(double size, {bool bold = false}) =>
        (useGoogleFonts ? GoogleFonts.notoSansBengali : _plain)(
          fontSize: size,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          color: Colors.black,
          height: 1.25,
        );

    TextPainter layoutText(String text, TextStyle s, double maxWidth,
        {TextAlign align = TextAlign.left}) {
      return TextPainter(
        text: TextSpan(text: text, style: s),
        textAlign: align,
        textDirection: ui.TextDirection.ltr,
      )..layout(
          minWidth: align == TextAlign.left ? 0 : maxWidth, maxWidth: maxWidth);
    }

    void centered(String text, TextStyle s) {
      final tp = layoutText(text, s, contentWidth, align: TextAlign.center);
      tp.paint(canvas, Offset(pad, y));
      y += tp.height;
    }

    void row(String left, String right, TextStyle s) {
      final rightTp = layoutText(right, s, contentWidth * 0.6);
      final leftTp =
          layoutText(left, s, contentWidth - rightTp.width - 8 * scale);
      leftTp.paint(canvas, Offset(pad, y));
      rightTp.paint(canvas, Offset(width - pad - rightTp.width, y));
      y += leftTp.height > rightTp.height ? leftTp.height : rightTp.height;
    }

    void divider({bool dashed = true}) {
      y += 4 * scale;
      final paint = Paint()
        ..color = Colors.black
        ..strokeWidth = 2 * scale;
      if (dashed) {
        double x = pad;
        while (x < width - pad) {
          canvas.drawLine(Offset(x, y),
              Offset((x + 8 * scale).clamp(0, width - pad), y), paint);
          x += 14 * scale;
        }
      } else {
        canvas.drawLine(Offset(pad, y), Offset(width - pad, y), paint);
      }
      y += 6 * scale;
    }

    // Header
    if (logo != null) {
      final size = 72.0 * scale;
      final dst = Rect.fromLTWH((width - size) / 2, y, size, size);
      paintImage(canvas: canvas, rect: dst, image: logo, fit: BoxFit.contain);
      y += size + 4 * scale;
    }
    centered(data.shop.name, style(base * 1.3, bold: true));
    final subtitle = data.shop.subtitle;
    if (subtitle != null) centered(subtitle, style(base * 0.8));
    if (data.title != null) {
      y += 2 * scale;
      centered(data.title!, style(base * 0.95, bold: true));
    }
    divider();

    final small = style(base * 0.85);
    if (data.receiptNumber != null)
      row('রিসিপ্ট নং', '#${data.receiptNumber}', small);
    row('তারিখ', DateFormat('dd/MM/yy hh:mm a').format(data.date), small);
    if (data.partyName != null && data.partyName!.trim().isNotEmpty) {
      row(data.partyLabel ?? 'গ্রাহক', data.partyName!.trim(), small);
    }
    divider();

    // Items
    final body = style(base);
    for (final line in data.lines) {
      final label =
          line.quantity == null ? line.name : '${line.name} (${line.quantity})';
      row(label, money(line.amount), body);
    }
    if (data.lines.isNotEmpty) divider();

    // Totals
    row('মোট', money(data.total), style(base * 1.1, bold: true));
    if (data.paid != null) row('পরিশোধ', money(data.paid!), body);
    if (data.due != null && data.due! > 0) row('বাকি', money(data.due!), body);
    if (data.paymentMethod != null) row('পেমেন্ট', data.paymentMethod!, small);
    if (data.note != null && data.note!.trim().isNotEmpty) {
      y += 4 * scale;
      final tp = layoutText(data.note!.trim(), small, contentWidth);
      tp.paint(canvas, Offset(pad, y));
      y += tp.height;
    }

    for (final pay in data.paymentQrs) {
      y += 10 * scale;
      divider();
      y += 6 * scale;
      centered('${pay.providerLabel}-এ পেমেন্ট করুন', style(base, bold: true));
      y += 6 * scale;
      final qrSize = 150.0 * scale;
      final rect = Rect.fromLTWH((width - qrSize) / 2, y, qrSize, qrSize);
      final image = pay.image;
      if (image != null) {
        final src = Rect.fromLTWH(
            0, 0, image.width.toDouble(), image.height.toDouble());
        final fitted = applyBoxFit(BoxFit.contain, src.size, rect.size);
        final dst = Alignment.center.inscribe(fitted.destination, rect);
        canvas.drawImageRect(image, src, dst,
            Paint()..filterQuality = FilterQuality.high);
      } else {
        final painter = QrPainter(
          data: pay.accountNumber,
          version: QrVersions.auto,
          gapless: true,
          eyeStyle: const QrEyeStyle(
              eyeShape: QrEyeShape.square, color: Colors.black),
          dataModuleStyle: const QrDataModuleStyle(
              dataModuleShape: QrDataModuleShape.square, color: Colors.black),
        );
        canvas.save();
        canvas.translate(rect.left, rect.top);
        painter.paint(canvas, rect.size);
        canvas.restore();
      }
      y += qrSize + 4 * scale;
      centered(pay.accountNumber, style(base, bold: true));
      final name = pay.accountName?.trim() ?? '';
      if (name.isNotEmpty) centered(name, style(base * 0.9));
    }

    if (layout.showQr) {
      y += 10 * scale;
      final qrSize = 150.0 * scale;
      final painter = QrPainter(
        data: data.effectiveQrPayload,
        version: QrVersions.auto,
        gapless: true,
        eyeStyle:
            const QrEyeStyle(eyeShape: QrEyeShape.square, color: Colors.black),
        dataModuleStyle: const QrDataModuleStyle(
            dataModuleShape: QrDataModuleShape.square, color: Colors.black),
      );
      canvas.save();
      canvas.translate((width - qrSize) / 2, y);
      painter.paint(canvas, Size(qrSize, qrSize));
      canvas.restore();
      y += qrSize;
    }

    if (layout.footer.trim().isNotEmpty) {
      y += 10 * scale;
      centered(layout.footer.trim(), style(base * 0.9));
    }
    y += pad * 2;

    final picture = recorder.endRecording();
    final image = await picture.toImage(width.toInt(), y.ceil());
    picture.dispose();
    return image;
  }

  /// Converts a rendered receipt to an [img.Image] for ESC/POS raster output.
  static Future<img.Image> toRasterImage(ui.Image image) async {
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (bytes == null) throw StateError('Could not read receipt image');
    return img.Image.fromBytes(
      width: image.width,
      height: image.height,
      bytes: bytes.buffer,
      numChannels: 4,
      order: img.ChannelOrder.rgba,
    );
  }

  /// PNG bytes of a rendered receipt, for sharing.
  static Future<Uint8List> toPng(ui.Image image) async {
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    if (bytes == null) throw StateError('Could not encode receipt image');
    return bytes.buffer.asUint8List();
  }

  static Future<ui.Image?> _loadLogo(String? url) async {
    final key = (url == null || url.trim().isEmpty) ? _fallbackLogoAsset : url;
    final cached = _logoCache[key];
    if (cached != null) return cached;
    Uint8List? bytes;
    if (key != _fallbackLogoAsset) {
      try {
        final response =
            await http.get(Uri.parse(key)).timeout(const Duration(seconds: 4));
        if (response.statusCode == 200) bytes = response.bodyBytes;
      } catch (_) {}
    }
    try {
      bytes ??=
          (await rootBundle.load(_fallbackLogoAsset)).buffer.asUint8List();
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 160);
      final frame = await codec.getNextFrame();
      _logoCache[key] = frame.image;
      return frame.image;
    } catch (_) {
      return null;
    }
  }
}
