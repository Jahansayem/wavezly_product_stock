import 'dart:async';

import 'package:sqflite/sqflite.dart';

import 'package:wavezly/config/database_config.dart';
import 'package:wavezly/models/warranty.dart';

class WarrantyDao {
  static final WarrantyDao _instance = WarrantyDao._internal();
  factory WarrantyDao() => _instance;
  WarrantyDao._internal();

  Database get _db => DatabaseConfig.database;

  String get tableName => 'warranties';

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

  Future<void> upsert(Warranty warranty) async {
    final map = warranty.toMap();
    map['is_synced'] = 0;
    map['last_synced_at'] = null;
    await _db.insert(
      tableName,
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Warranty?> getById(String id) async {
    final rows = await _db.query(
      tableName,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : Warranty.fromMap(rows.first);
  }

  /// Warranties of [userId], soonest expiry first, excluding voided ones.
  /// [soldFrom] is inclusive and [soldTo] exclusive; [productId] limits them to one product;
  /// [search] matches product, serial, customer name or phone.
  Future<List<Warranty>> getWarranties(
    String userId, {
    DateTime? soldFrom,
    DateTime? soldTo,
    String? productId,
    String? search,
  }) async {
    final where = <String>['user_id = ?', 'status != ?'];
    final args = <Object?>[userId, WarrantyStatus.voided];
    if (productId != null) {
      where.add('product_id = ?');
      args.add(productId);
    }
    if (soldFrom != null) {
      where.add('sold_at >= ?');
      args.add(soldFrom.toUtc().toIso8601String());
    }
    if (soldTo != null) {
      where.add('sold_at < ?');
      args.add(soldTo.toUtc().toIso8601String());
    }
    final query = search?.trim() ?? '';
    if (query.isNotEmpty) {
      where.add('(product_name LIKE ? OR serial LIKE ? '
          'OR customer_name LIKE ? OR customer_phone LIKE ?)');
      final like = '%$query%';
      args.addAll([like, like, like, like]);
    }

    final rows = await _db.query(
      tableName,
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'expires_at ASC',
    );
    return rows.map(Warranty.fromMap).toList();
  }
}
