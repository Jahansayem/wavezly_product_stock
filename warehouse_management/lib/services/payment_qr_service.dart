import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'package:wavezly/config/database_config.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/config/sync_config.dart';
import 'package:wavezly/database/dao/payment_qr_dao.dart';
import 'package:wavezly/models/payment_qr.dart';
import 'package:wavezly/services/image_storage_service.dart';
import 'package:wavezly/services/receipt_renderer.dart';
import 'package:wavezly/sync/connectivity_service.dart';
import 'package:wavezly/sync/sync_service.dart';

/// Saves the shop's bKash/Nagad/Rocket payment QR settings locally, queues
/// them for Supabase sync, uploads custom QR images and supplies the QRs
/// printed on receipts.
class PaymentQrService {
  static final PaymentQrService _instance = PaymentQrService._internal();
  factory PaymentQrService() => _instance;
  PaymentQrService._internal();

  final PaymentQrDao _dao = PaymentQrDao();
  final SyncService _syncService = SyncService();
  final ConnectivityService _connectivity = ConnectivityService();

  String? get userId {
    try {
      return SupabaseConfig.client.auth.currentUser?.id;
    } catch (_) {
      return null; // Supabase not initialized
    }
  }

  Stream<int> watchChanges() => _dao.watchChanges();

  /// The saved row of each provider that has one. Moves numbers saved by the
  /// older screen (app_settings `bkash_number` / `nagad_number`) into rows
  /// the first time.
  Future<Map<PaymentProvider, PaymentQr>> load() async {
    final uid = userId;
    if (uid == null) return {};
    var rows = await _dao.getAll(uid);
    if (rows.isEmpty) {
      await _importLegacy(uid);
      rows = await _dao.getAll(uid);
    }
    return {for (final r in rows) r.provider: r};
  }

  /// A new, unsaved row for [provider].
  PaymentQr draft(PaymentProvider provider) {
    final now = DateTime.now();
    return PaymentQr(
      id: const Uuid().v4(),
      userId: userId ?? '',
      provider: provider,
      accountNumber: '',
      createdAt: now,
      updatedAt: now,
    );
  }

  /// Saves [qr] and queues it for sync. [isNew] picks insert vs update.
  Future<PaymentQr> save(PaymentQr qr, {required bool isNew}) async {
    final uid = userId;
    if (uid == null) throw StateError('Not signed in');
    final saved = PaymentQr(
      id: qr.id,
      userId: uid,
      provider: qr.provider,
      accountType: qr.accountType,
      accountNumber: qr.accountNumber,
      accountName: qr.accountName,
      qrImageUrl: qr.qrImageUrl,
      printOnReceipt: qr.printOnReceipt,
      showOnline: qr.showOnline,
      createdAt: qr.createdAt,
      updatedAt: DateTime.now(),
    );
    await _dao.upsert(saved);
    await _syncService.queueOperation(
      operation:
          isNew ? SyncConfig.operationInsert : SyncConfig.operationUpdate,
      tableName: _dao.tableName,
      recordId: saved.id,
      data: saved.toMap(),
    );
    await _dao.notifyChanged();
    if (await _connectivity.checkOnline()) {
      unawaited(_syncService.syncNow());
    }
    return saved;
  }

  /// Uploads a picked QR image for [provider] and returns its public URL.
  /// Keeps a local copy so receipts print it offline.
  Future<String> uploadImage(PaymentProvider provider, File file) async {
    final url = await ImageStorageService().uploadPaymentQrImage(file);
    try {
      final cached = await _cacheFile(url);
      await file.copy(cached.path);
    } catch (e) {
      debugPrint('PaymentQr: could not cache image: $e');
    }
    return url;
  }

  /// Removes an uploaded image from storage (best effort).
  Future<void> deleteImage(String url) async {
    await ImageStorageService().deletePaymentQrImage(url);
    try {
      final cached = await _cacheFile(url);
      if (await cached.exists()) await cached.delete();
    } catch (_) {}
  }

  /// The wallet QRs to print on a sale receipt. Never throws: printing must
  /// work even when this fails.
  Future<List<ReceiptPaymentQr>> receiptQrs() async {
    try {
      final uid = userId;
      if (uid == null) return const [];
      final rows = await _dao.enabledForReceipt(uid);
      final result = <ReceiptPaymentQr>[];
      for (final row in rows) {
        result.add(ReceiptPaymentQr(
          providerLabel: row.provider.banglaLabel,
          accountNumber: row.accountNumber,
          accountName: row.accountName,
          image: row.hasUploadedImage ? await _loadImage(row.qrImageUrl!) : null,
        ));
      }
      return result;
    } catch (e) {
      debugPrint('PaymentQr: receipt QRs failed: $e');
      return const [];
    }
  }

  // ---- Internals ----

  Future<void> _importLegacy(String uid) async {
    try {
      final legacy = await DatabaseConfig.database.query(
        'app_settings',
        where: 'key IN (?, ?)',
        whereArgs: ['bkash_number', 'nagad_number'],
      );
      for (final row in legacy) {
        final value = (row['value'] as String?)?.trim() ?? '';
        if (value.isEmpty) continue;
        final provider = row['key'] == 'bkash_number'
            ? PaymentProvider.bkash
            : PaymentProvider.nagad;
        await save(draft(provider).copyWith(accountNumber: value),
            isNew: true);
      }
      if (legacy.isNotEmpty) {
        await DatabaseConfig.database.delete(
          'app_settings',
          where: 'key IN (?, ?)',
          whereArgs: ['bkash_number', 'nagad_number'],
        );
      }
    } catch (e) {
      debugPrint('PaymentQr: legacy import failed: $e');
    }
  }

  Future<File> _cacheFile(String url) async {
    final dir = Directory(
        p.join((await getApplicationDocumentsDirectory()).path, 'payment_qr'));
    if (!await dir.exists()) await dir.create(recursive: true);
    final name = Uri.parse(url).pathSegments.last;
    return File(p.join(dir.path, name));
  }

  Future<ui.Image?> _loadImage(String url) async {
    try {
      final file = await _cacheFile(url);
      if (!await file.exists()) {
        final response =
            await http.get(Uri.parse(url)).timeout(const Duration(seconds: 5));
        if (response.statusCode != 200) return null;
        await file.writeAsBytes(response.bodyBytes, flush: true);
      }
      final codec = await ui.instantiateImageCodec(await file.readAsBytes(),
          targetWidth: 400);
      final frame = await codec.getNextFrame();
      return frame.image;
    } catch (e) {
      debugPrint('PaymentQr: could not load QR image: $e');
      return null;
    }
  }
}
