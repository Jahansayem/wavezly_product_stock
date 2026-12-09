import 'dart:async';

import 'package:sqflite/sqflite.dart';

import 'package:wavezly/config/database_config.dart';
import 'package:wavezly/models/stock_movement.dart';

class StockMovementDao {
  static final StockMovementDao _instance = StockMovementDao._internal();
  factory StockMovementDao() => _instance;
  StockMovementDao._internal();

  Database get _db => DatabaseConfig.database;

  String get tableName => 'stock_movements';

  StreamController<int>? _changesController;
  int _changeVersion = 0;

  Stream<int> watchChanges() {
    _changesController ??= StreamController<int>.broadcast();
    return _changesController!.stream;
  }

  Future<void> notifyChanged() async {
    if (_changesController != null && !_changesController!.isClosed) {
      _changesController!.add(++_changeVersion);
    }
  }

  Future<void> insertMovement(StockMovement movement) async {
    final map = movement.toMap();
    map['is_synced'] = 0;
    map['last_synced_at'] = null;
    await _db.insert(
      tableName,
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Movements of [userId], newest first. [from] is inclusive and [to]
  /// exclusive; [productId] limits them to one product; [search] matches the
  /// product name.
  Future<List<StockMovement>> getMovements(
    String userId, {
    DateTime? from,
    DateTime? to,
    String? productId,
    String? search,
  }) async {
    final where = <String>['user_id = ?'];
    final args = <Object?>[userId];
    if (productId != null) {
      where.add('product_id = ?');
      args.add(productId);
    }
    if (from != null) {
      where.add('created_at >= ?');
      args.add(from.toUtc().toIso8601String());
    }
    if (to != null) {
      where.add('created_at < ?');
      args.add(to.toUtc().toIso8601String());
    }
    final query = search?.trim() ?? '';
    if (query.isNotEmpty) {
      where.add('product_name LIKE ?');
      args.add('%$query%');
    }

    final rows = await _db.query(
      tableName,
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'created_at DESC',
    );
    return rows.map(StockMovement.fromMap).toList();
  }
}
