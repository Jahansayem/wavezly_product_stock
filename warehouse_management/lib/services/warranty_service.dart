import 'dart:async';

import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/config/sync_config.dart';
import 'package:wavezly/database/dao/warranty_dao.dart';
import 'package:wavezly/models/warranty.dart';
import 'package:wavezly/sync/connectivity_service.dart';
import 'package:wavezly/sync/sync_service.dart';

/// Creates, lists and claims warranties: writes locally, then queues the row
/// for Supabase sync.
class WarrantyService {
  static final WarrantyService _instance = WarrantyService._internal();
  factory WarrantyService() => _instance;
  WarrantyService._internal();

  final WarrantyDao _dao = WarrantyDao();
  final SyncService _syncService = SyncService();
  final ConnectivityService _connectivity = ConnectivityService();

  String? get _userId => SupabaseConfig.client.auth.currentUser?.id;

  Stream<int> watchChanges() => _dao.watchChanges();

  Future<List<Warranty>> getWarranties({
    DateTime? soldFrom,
    DateTime? soldTo,
    String? productId,
    String? search,
  }) async {
    final userId = _userId;
    if (userId == null) return [];
    return _dao.getWarranties(
      userId,
      soldFrom: soldFrom,
      soldTo: soldTo,
      productId: productId,
      search: search,
    );
  }

  /// Creates one warranty per unit sold in [drafts]. Best-effort: a failure
  /// is logged and never breaks the sale that triggered it.
  Future<void> createForSale({
    required String saleId,
    required DateTime soldAt,
    required List<WarrantyDraft> drafts,
    String? customerId,
    String? customerName,
    String? customerPhone,
  }) async {
    try {
      final userId = _userId;
      if (userId == null) return;
      final rows = <Warranty>[];
      for (final draft in drafts) {
        if (!draft.period.isValid || draft.quantity <= 0) continue;
        final serials =
            draft.serials.map((s) => s.trim()).where((s) => s.isNotEmpty);
        final serialList = serials.toList();
        // One row per serial; units without a serial still get a row.
        final count =
            serialList.length > draft.quantity ? serialList.length : draft.quantity;
        for (var i = 0; i < count; i++) {
          rows.add(_build(
            userId: userId,
            productId: draft.productId,
            productName: draft.productName,
            period: draft.period,
            soldAt: soldAt,
            saleId: saleId,
            customerId: customerId,
            customerName: customerName,
            customerPhone: customerPhone,
            serial: i < serialList.length ? serialList[i] : null,
          ));
        }
      }
      await _saveAll(rows);
    } catch (e) {
      print('⚠️ [WarrantyService] Could not create sale warranties: $e');
    }
  }

  /// Adds a warranty by hand. Throws when not signed in or the period is
  /// empty.
  Future<Warranty> addManual({
    required String productName,
    required WarrantyPeriod period,
    required DateTime soldAt,
    String? productId,
    String? customerId,
    String? customerName,
    String? customerPhone,
    String? serial,
  }) async {
    final userId = _userId;
    if (userId == null) throw StateError('Not signed in');
    if (!period.isValid) throw ArgumentError('Warranty period is empty');
    final warranty = _build(
      userId: userId,
      productId: productId,
      productName: productName,
      period: period,
      soldAt: soldAt,
      customerId: customerId,
      customerName: _blankToNull(customerName),
      customerPhone: _blankToNull(customerPhone),
      serial: _blankToNull(serial),
    );
    await _saveAll([warranty]);
    return warranty;
  }

  /// Records a claim: appends a dated note and marks the warranty claimed.
  Future<void> claim(Warranty warranty, String note) async {
    final now = DateTime.now();
    final stamp = DateFormat('dd/MM/yyyy').format(now);
    final entry = '[$stamp] ${note.trim()}';
    final previous = warranty.claimNotes?.trim() ?? '';
    final updated = warranty.copyWith(
      status: WarrantyStatus.claimed,
      claimNotes: previous.isEmpty ? entry : '$previous\n$entry',
      claimedAt: now,
      updatedAt: now,
    );
    await _dao.upsert(updated);
    await _syncService.queueOperation(
      operation: SyncConfig.operationUpdate,
      tableName: _dao.tableName,
      recordId: updated.id,
      data: updated.toMap(),
    );
    await _afterWrite();
  }

  Warranty _build({
    required String userId,
    required String productName,
    required WarrantyPeriod period,
    required DateTime soldAt,
    String? productId,
    String? saleId,
    String? customerId,
    String? customerName,
    String? customerPhone,
    String? serial,
  }) {
    final now = DateTime.now();
    return Warranty(
      id: const Uuid().v4(),
      userId: userId,
      productId: productId,
      productName: productName,
      saleId: saleId,
      customerId: customerId,
      customerName: customerName,
      customerPhone: customerPhone,
      serial: serial,
      soldAt: soldAt,
      periodMonths: period.months,
      expiresAt: period.expiryFrom(soldAt),
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> _saveAll(List<Warranty> rows) async {
    if (rows.isEmpty) return;
    for (final w in rows) {
      await _dao.upsert(w);
      await _syncService.queueOperation(
        operation: SyncConfig.operationInsert,
        tableName: _dao.tableName,
        recordId: w.id,
        data: w.toMap(),
      );
    }
    await _afterWrite();
  }

  Future<void> _afterWrite() async {
    await _dao.notifyChanged();
    if (await _connectivity.checkOnline()) {
      unawaited(_syncService.syncNow());
    }
  }

  static String? _blankToNull(String? s) =>
      (s == null || s.trim().isEmpty) ? null : s.trim();
}
