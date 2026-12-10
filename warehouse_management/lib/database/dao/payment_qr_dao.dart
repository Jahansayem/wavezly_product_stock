import 'dart:async';

import 'package:sqflite/sqflite.dart';

import 'package:wavezly/config/database_config.dart';
import 'package:wavezly/models/payment_qr.dart';

class PaymentQrDao {
  static final PaymentQrDao _instance = PaymentQrDao._internal();
  factory PaymentQrDao() => _instance;
  PaymentQrDao._internal();

  Database get _db => DatabaseConfig.database;

  String get tableName => 'payment_qr';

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

  /// Saves [qr]. The unique (user_id, provider) index makes this replace the
  /// provider's previous row.
  Future<void> upsert(PaymentQr qr) async {
    final map = qr.toMap();
    map['print_on_receipt'] = qr.printOnReceipt ? 1 : 0;
    map['show_online'] = qr.showOnline ? 1 : 0;
    map['is_synced'] = 0;
    map['last_synced_at'] = null;
    await _db.insert(
      tableName,
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<PaymentQr>> getAll(String userId) async {
    final rows = await _db.query(
      tableName,
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    return rows.map(PaymentQr.fromMap).toList();
  }

  Future<PaymentQr?> getByProvider(
      String userId, PaymentProvider provider) async {
    final rows = await _db.query(
      tableName,
      where: 'user_id = ? AND provider = ?',
      whereArgs: [userId, provider.key],
      limit: 1,
    );
    return rows.isEmpty ? null : PaymentQr.fromMap(rows.first);
  }

  /// Wallets to print on receipts, in provider order.
  Future<List<PaymentQr>> enabledForReceipt(String userId) async {
    final rows = await _db.query(
      tableName,
      where: "user_id = ? AND print_on_receipt = 1 AND account_number != ''",
      whereArgs: [userId],
    );
    final list = rows.map(PaymentQr.fromMap).toList()
      ..sort((a, b) => a.provider.index.compareTo(b.provider.index));
    return list;
  }
}
