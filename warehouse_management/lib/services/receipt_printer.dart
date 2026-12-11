import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:printing/printing.dart';
import 'package:wavezly/functions/toast.dart';
import 'package:wavezly/models/purchase.dart';
import 'package:wavezly/models/purchase_item.dart';
import 'package:wavezly/models/sale.dart';
import 'package:wavezly/models/sale_item.dart';
import 'package:wavezly/my_app.dart';
import 'package:wavezly/screens/printer/printer_screen.dart';
import 'package:wavezly/services/payment_qr_service.dart';
import 'package:wavezly/services/printer_settings.dart';
import 'package:wavezly/services/receipt_renderer.dart';
import 'package:wavezly/utils/number_formatter.dart';

/// A paired Bluetooth device.
class PrinterDevice {
  const PrinterDevice({required this.name, required this.mac});

  final String name;
  final String mac;
}

/// Connects to a Bluetooth thermal printer and prints receipts on it.
///
/// Receipts are drawn by [ReceiptRenderer] and sent as ESC/POS raster images,
/// so Bangla text prints correctly on any printer.
class ReceiptPrinter {
  ReceiptPrinter._();

  static final ReceiptPrinter instance = ReceiptPrinter._();

  static const MethodChannel _settingsChannel =
      MethodChannel('com.inventory.management/bluetooth_settings');

  /// The connected printer, or null while none is connected.
  final ValueNotifier<PrinterDevice?> connected =
      ValueNotifier<PrinterDevice?>(null);

  bool _busy = false;

  bool get _supported => !kIsWeb && Platform.isAndroid;

  /// Asks for the Bluetooth permissions. Returns true when granted.
  Future<bool> ensurePermissions() async {
    if (!_supported) return false;
    final statuses =
        await [Permission.bluetoothConnect, Permission.bluetoothScan].request();
    final granted = statuses.values.every((s) => s.isGranted || s.isLimited);
    if (!granted) {
      showTextToast('ব্লুটুথ অনুমতি প্রয়োজন');
    }
    return granted;
  }

  Future<bool> isBluetoothOn() async {
    if (!_supported) return false;
    try {
      return await PrintBluetoothThermal.bluetoothEnabled;
    } catch (_) {
      return false;
    }
  }

  /// Lists the printers paired in the phone's Bluetooth settings.
  Future<List<PrinterDevice>> scanPaired() async {
    if (!await ensurePermissions()) return [];
    if (!await isBluetoothOn()) {
      showTextToast('ব্লুটুথ চালু করুন');
      return [];
    }
    final list = await PrintBluetoothThermal.pairedBluetooths;
    return list
        .map((d) => PrinterDevice(
            name: d.name.trim().isEmpty ? d.macAdress : d.name,
            mac: d.macAdress))
        .toList();
  }

  /// Opens the phone's Bluetooth settings to pair a new printer.
  Future<void> openBluetoothSettings() async {
    if (!_supported) return;
    try {
      await _settingsChannel.invokeMethod('open');
    } catch (_) {
      showTextToast('ফোনের সেটিংস > ব্লুটুথ থেকে প্রিন্টার পেয়ার করুন');
    }
  }

  Future<bool> connect(PrinterDevice device) async {
    if (!await ensurePermissions()) return false;
    try {
      if (await PrintBluetoothThermal.connectionStatus) {
        await PrintBluetoothThermal.disconnect;
      }
      final ok =
          await PrintBluetoothThermal.connect(macPrinterAddress: device.mac);
      if (ok) {
        connected.value = device;
        await PrinterSettings.setSavedPrinter(
            mac: device.mac, name: device.name);
      }
      return ok;
    } catch (e) {
      debugPrint('Printer connect failed: $e');
      return false;
    }
  }

  Future<void> disconnect() async {
    try {
      await PrintBluetoothThermal.disconnect;
    } catch (_) {}
    connected.value = null;
    await PrinterSettings.setSavedPrinter(mac: null);
  }

  /// Refreshes [connected] from the plugin; reconnects to the saved printer.
  Future<bool> ensureConnected() async {
    if (!_supported) return false;
    try {
      if (await PrintBluetoothThermal.connectionStatus) {
        connected.value ??= PrinterDevice(
          name: PrinterSettings.savedPrinterName.value ?? 'প্রিন্টার',
          mac: PrinterSettings.savedPrinterMac.value ?? '',
        );
        return true;
      }
    } catch (_) {}
    connected.value = null;
    final mac = PrinterSettings.savedPrinterMac.value;
    if (mac == null || mac.isEmpty) return false;
    final statuses =
        await [Permission.bluetoothConnect, Permission.bluetoothScan].request();
    if (!statuses.values.every((s) => s.isGranted || s.isLimited)) return false;
    if (!await isBluetoothOn()) return false;
    try {
      final ok = await PrintBluetoothThermal.connect(macPrinterAddress: mac);
      if (ok) {
        connected.value = PrinterDevice(
            name: PrinterSettings.savedPrinterName.value ?? mac, mac: mac);
      }
      return ok;
    } catch (_) {
      return false;
    }
  }

  ReceiptLayout currentLayout() => ReceiptLayout(
        paperMm: PrinterSettings.paperMm.value,
        showLogo: PrinterSettings.showLogo.value,
        showQr: PrinterSettings.showQr.value,
        footer: PrinterSettings.footerText.value,
      );

  /// Prints [data]. Shows a message and returns false when it cannot.
  Future<bool> printReceipt(ReceiptData data) async {
    if (!_supported) {
      showTextToast('প্রিন্ট শুধু অ্যান্ড্রয়েডে সমর্থিত');
      return false;
    }
    if (_busy) {
      showTextToast('প্রিন্ট চলছে, অপেক্ষা করুন');
      return false;
    }
    _busy = true;
    try {
      if (!await ensureConnected()) {
        _showNotConnected();
        return false;
      }
      final layout = currentLayout();
      final image = await ReceiptRenderer.render(data, layout);
      for (final pay in data.paymentQrs) {
        pay.image?.dispose();
      }
      final bytes = await _escPosBytes(image, layout.paperMm);
      image.dispose();
      final ok = await PrintBluetoothThermal.writeBytes(bytes);
      if (!ok) showTextToast('প্রিন্ট ব্যর্থ হয়েছে');
      return ok;
    } catch (e) {
      debugPrint('Receipt print failed: $e');
      showTextToast('প্রিন্ট ব্যর্থ হয়েছে');
      return false;
    } finally {
      _busy = false;
    }
  }

  Future<bool> printTest() async {
    final shop = await ReceiptShopInfo.load();
    final ok = await printReceipt(ReceiptData(
      shop: shop,
      title: 'টেস্ট প্রিন্ট',
      date: DateTime.now(),
      lines: const [ReceiptLine(name: 'প্রিন্টার ঠিক আছে ✓', amount: 0)],
      total: 0,
      paymentQrs: await PaymentQrService().receiptQrs(),
    ));
    if (ok) showTextToast('টেস্ট প্রিন্ট পাঠানো হয়েছে');
    return ok;
  }

  /// Prints the receipt of a sale. Pass [items] when they are known;
  /// otherwise the sale's product details are printed as a note.
  Future<bool> printSale(Sale sale,
      {List<ReceiptLine> items = const []}) async {
    final data = await saleReceipt(sale, items: items);
    return printReceipt(data);
  }

  /// Prints the receipt of [sale] using its stored [items].
  Future<bool> printSaleWithItems(Sale sale, List<SaleItem> items) {
    return printSale(sale, items: items.map(lineFromSaleItem).toList());
  }

  Future<bool> printPurchase(
      Purchase purchase, List<PurchaseItem> items) async {
    return printReceipt(await purchaseReceipt(purchase, items));
  }

  /// Prints a quick cash sale, which has an amount but no item list.
  Future<bool> printQuickSale({
    required double amount,
    String? mobile,
    String? details,
    required DateTime date,
  }) async {
    final shop = await ReceiptShopInfo.load();
    return printReceipt(ReceiptData(
      shop: shop,
      title: 'বিক্রয় রিসিপ্ট',
      date: date,
      partyLabel: 'মোবাইল',
      partyName: mobile,
      total: amount,
      paid: amount,
      paymentMethod: 'নগদ',
      note: details,
      paymentQrs: await PaymentQrService().receiptQrs(),
    ));
  }

  /// Shares a purchase receipt as a PDF (the printed receipt as one page).
  Future<void> sharePurchasePdf(
      Purchase purchase, List<PurchaseItem> items) async {
    try {
      final data = await purchaseReceipt(purchase, items);
      final layout = currentLayout();
      final image = await ReceiptRenderer.render(data, layout);
      final png = await ReceiptRenderer.toPng(image);
      final widthPt = layout.paperMm * PdfPageFormat.mm;
      final heightPt = widthPt * image.height / image.width;
      image.dispose();

      final doc = pw.Document();
      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat(widthPt, heightPt),
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.fill),
      ));
      final number = purchase.purchaseNumber ?? purchase.id ?? 'purchase';
      await Printing.sharePdf(
        bytes: await doc.save(),
        filename: 'purchase-receipt-$number.pdf',
      );
    } catch (e) {
      debugPrint('Purchase receipt share failed: $e');
      showTextToast('রিসিপ্ট শেয়ার করা যায়নি');
    }
  }

  // ---- Receipt builders ----

  static String _qty(int quantity, double unitPrice) =>
      '${NumberFormatter.formatIntToBengali(quantity)} × '
      '${NumberFormatter.formatToBengali(unitPrice, decimals: unitPrice % 1 == 0 ? 0 : 2)}';

  static ReceiptLine lineFromSaleItem(SaleItem item) {
    final qty = item.quantity ?? 1;
    final unit = item.unitPrice ?? 0;
    return ReceiptLine(
      name: item.productName ?? 'পণ্য',
      quantity: _qty(qty, unit),
      amount: item.subtotal ?? unit * qty,
    );
  }

  static ReceiptLine line(String name, int quantity, double unitPrice) =>
      ReceiptLine(
        name: name,
        quantity: _qty(quantity, unitPrice),
        amount: unitPrice * quantity,
      );

  static String paymentMethodLabel(String? method) {
    switch (method) {
      case 'cash':
        return 'নগদ';
      case 'due':
        return 'বাকি';
      case 'mobile_banking':
      case 'bkash':
      case 'nagad':
        return 'মোবাইল ব্যাংকিং';
      case 'bank_check':
      case 'bank':
        return 'ব্যাংক';
      case 'card':
        return 'কার্ড';
      default:
        return method ?? 'নগদ';
    }
  }

  Future<ReceiptData> saleReceipt(Sale sale,
      {List<ReceiptLine> items = const []}) async {
    final shop = await ReceiptShopInfo.load();
    final total = sale.totalAmount ?? 0;
    final isDue = sale.paymentMethod == 'due';
    return ReceiptData(
      shop: shop,
      title: 'বিক্রয় রিসিপ্ট',
      receiptNumber: sale.saleNumber,
      date: sale.saleDate ?? sale.createdAt ?? DateTime.now(),
      partyLabel: 'গ্রাহক',
      partyName: sale.customerName ?? sale.customerPhone,
      lines: items,
      total: total,
      paid: isDue ? null : (sale.cashReceived ?? total),
      due: isDue ? total : null,
      paymentMethod: paymentMethodLabel(sale.paymentMethod),
      note: items.isEmpty ? sale.productDetails : null,
      paymentQrs: await PaymentQrService().receiptQrs(),
    );
  }

  Future<ReceiptData> purchaseReceipt(
      Purchase purchase, List<PurchaseItem> items) async {
    final shop = await ReceiptShopInfo.load();
    return ReceiptData(
      shop: shop,
      title: 'ক্রয় রিসিপ্ট',
      receiptNumber: purchase.purchaseNumber,
      date: purchase.purchaseDate,
      partyLabel: 'সরবরাহকারী',
      partyName: purchase.supplierName,
      lines: items
          .map((i) => ReceiptLine(
                name: i.productName,
                quantity: _qty(i.quantity, i.costPrice),
                amount: i.totalCost,
              ))
          .toList(),
      total: purchase.totalAmount,
      paid: purchase.paidAmount,
      due: purchase.dueAmount,
      paymentMethod: paymentMethodLabel(purchase.paymentMethod),
      note: purchase.comment,
    );
  }

  // ---- Internals ----

  Future<List<int>> _escPosBytes(ui.Image image, int paperMm) async {
    final raster = await ReceiptRenderer.toRasterImage(image);
    final profile = await CapabilityProfile.load();
    final generator =
        Generator(paperMm >= 80 ? PaperSize.mm80 : PaperSize.mm58, profile);
    final bytes = <int>[];
    bytes.addAll(generator.reset());
    // Send the bitmap in bands: many cheap printers drop one very tall image.
    const band = 200;
    for (int top = 0; top < raster.height; top += band) {
      final h = (raster.height - top) < band ? raster.height - top : band;
      final slice =
          img.copyCrop(raster, x: 0, y: top, width: raster.width, height: h);
      bytes.addAll(generator.imageRaster(slice));
    }
    bytes.addAll(generator.feed(3));
    bytes.addAll(generator.cut());
    return bytes;
  }

  void _showNotConnected() {
    final context = MyApp.navigatorKey.currentContext;
    final messenger =
        context == null ? null : ScaffoldMessenger.maybeOf(context);
    if (messenger == null) {
      showTextToast('প্রিন্টার সংযুক্ত নেই');
      return;
    }
    messenger.showSnackBar(SnackBar(
      content: Text('প্রিন্টার সংযুক্ত নেই', style: GoogleFonts.notoSansBengali()),
      action: SnackBarAction(
        label: 'সেটআপ',
        onPressed: () => MyApp.navigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => const PrinterScreen()),
        ),
      ),
    ));
  }
}
