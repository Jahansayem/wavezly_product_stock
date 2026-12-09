import 'dart:async';

import 'package:uuid/uuid.dart';

import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/config/sync_config.dart';
import 'package:wavezly/database/dao/stock_movement_dao.dart';
import 'package:wavezly/models/stock_movement.dart';
import 'package:wavezly/sync/connectivity_service.dart';
import 'package:wavezly/sync/sync_service.dart';
import 'package:wavezly/services/user_service.dart';

/// Writes rows to the `stock_movements` ledger (locally, then queued for
/// Supabase sync) and reads them back for the stock history screen.
///
/// Recording is best-effort: a failure is logged and never breaks the stock
/// write that triggered it.
class StockMovementService {
  static final StockMovementService _instance =
      StockMovementService._internal();
  factory StockMovementService() => _instance;
  StockMovementService._internal();

  final StockMovementDao _dao = StockMovementDao();
  final SyncService _syncService = SyncService();
  final ConnectivityService _connectivity = ConnectivityService();

  String? _cachedNameUserId;
  String? _cachedName;

  String? get _userId => SupabaseConfig.client.auth.currentUser?.id;

  Stream<int> watchChanges() => _dao.watchChanges();

  Future<List<StockMovement>> getMovements({
    DateTime? from,
    DateTime? to,
    String? productId,
    String? search,
  }) async {
    final userId = _userId;
    if (userId == null) return [];
    return _dao.getMovements(
      userId,
      from: from,
      to: to,
      productId: productId,
      search: search,
    );
  }

  /// Records one ledger row per [changes] entry whose quantity changed.
  Future<void> recordChanges(
    Iterable<StockChange> changes, {
    required String type,
    String? referenceId,
    String? referenceLabel,
    String? note,
  }) async {
    try {
      final userId = _userId;
      if (userId == null) return;
      final moved = changes.where((c) => c.delta != 0).toList();
      if (moved.isEmpty) return;

      final createdBy = await _currentUserName(userId);
      final now = DateTime.now();

      for (final change in moved) {
        final movement = StockMovement(
          id: const Uuid().v4(),
          userId: userId,
          productId: change.productId,
          productName: change.productName,
          quantityChange: change.delta,
          qtyBefore: change.before,
          qtyAfter: change.after,
          type: type,
          referenceId: referenceId,
          referenceLabel: referenceLabel,
          note: note,
          createdByName: createdBy,
          createdAt: now,
        );
        await _dao.insertMovement(movement);
        await _syncService.queueOperation(
          operation: SyncConfig.operationInsert,
          tableName: _dao.tableName,
          recordId: movement.id,
          data: movement.toMap(),
        );
      }

      await _dao.notifyChanged();
      if (await _connectivity.checkOnline()) {
        unawaited(_syncService.syncNow());
      }
    } catch (e) {
      print('⚠️ [StockMovementService] Could not record stock movement: $e');
    }
  }

  Future<String?> _currentUserName(String userId) async {
    if (_cachedNameUserId == userId && _cachedName != null) return _cachedName;

    String? name;
    try {
      final profile = await UserService()
          .getCurrentUserProfile()
          .timeout(const Duration(seconds: 2));
      name = profile?.name;
    } catch (_) {
      // Offline or slow: fall back to auth metadata below.
    }
    if (name == null || name.trim().isEmpty) {
      final meta = SupabaseConfig.client.auth.currentUser?.userMetadata;
      name = meta?['name'] as String?;
    }
    if (name != null && name.trim().isNotEmpty) {
      _cachedNameUserId = userId;
      _cachedName = name.trim();
    }
    return _cachedName ?? name;
  }
}
