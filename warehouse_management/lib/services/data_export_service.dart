import 'dart:io';

import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart';
import 'package:wavezly/config/database_config.dart';
import 'package:wavezly/config/sync_config.dart';
import 'package:wavezly/services/app_lock_service.dart';

/// ডাটা ডাউনলোড: exports every data table of the active shop to one Excel
/// workbook (one sheet per table) and opens the share sheet.
class DataExportService {
  DataExportService({Database? database}) : _databaseOverride = database;

  final Database? _databaseOverride;
  Database get _db => _databaseOverride ?? DatabaseConfig.database;

  /// Sync bookkeeping columns that mean nothing to the user.
  static const Set<String> hiddenColumns = {'is_synced', 'last_synced_at'};

  /// Tables exported, in sheet order.
  static List<String> get exportTables => [
        ...SyncConfig.syncTables,
        'sale_returns',
      ];

  /// Reads every exported table. Tables missing on this install are skipped.
  Future<Map<String, List<Map<String, Object?>>>> readAllTables() async {
    final result = <String, List<Map<String, Object?>>>{};
    for (final table in exportTables) {
      try {
        result[table] = await _db.query(table);
      } on DatabaseException catch (e) {
        if (!e.toString().contains('no such table')) rethrow;
      }
    }
    return result;
  }

  /// Builds the workbook. Pure, so it can be unit tested without a device.
  static Excel buildWorkbook(Map<String, List<Map<String, Object?>>> tables) {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet();

    tables.forEach((table, rows) {
      final sheet = excel[_sheetName(table)];
      final columns = <String>[];
      for (final row in rows) {
        for (final key in row.keys) {
          if (!hiddenColumns.contains(key) && !columns.contains(key)) {
            columns.add(key);
          }
        }
      }
      if (columns.isEmpty) {
        sheet.appendRow([TextCellValue('(no data)')]);
        return;
      }
      sheet.appendRow(columns.map<CellValue?>(TextCellValue.new).toList());
      for (final row in rows) {
        sheet.appendRow(
          columns.map<CellValue?>((column) => _cell(row[column])).toList(),
        );
      }
    });

    if (tables.isNotEmpty) {
      excel.setDefaultSheet(_sheetName(tables.keys.first));
      if (defaultSheet != null && !tables.keys.map(_sheetName).contains(defaultSheet)) {
        excel.delete(defaultSheet);
      }
    }
    return excel;
  }

  /// Writes the workbook to a temp file and returns it.
  Future<File> exportToFile({String? shopName}) async {
    final tables = await readAllTables();
    final bytes = buildWorkbook(tables).encode();
    if (bytes == null) {
      throw Exception('Could not encode the Excel file');
    }
    final dir = await getTemporaryDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final file = File(p.join(dir.path, 'halkhata_${_slug(shopName)}_$stamp.xlsx'));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Exports and opens the system share sheet.
  Future<void> exportAndShare({String? shopName}) async {
    final file = await exportToFile(shopName: shopName);
    await AppLockService.instance.runWithoutLock(
      () => SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(
              file.path,
              mimeType:
                  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
            ),
          ],
          subject: 'Halkhata data export',
        ),
      ),
    );
  }

  static String _sheetName(String table) =>
      table.length > 31 ? table.substring(0, 31) : table;

  static String _slug(String? name) {
    final cleaned = (name ?? '')
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9ঀ-৿]+'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    return cleaned.isEmpty || cleaned == '_' ? 'shop' : cleaned;
  }

  static CellValue? _cell(Object? value) {
    if (value == null) return null;
    if (value is int) return IntCellValue(value);
    if (value is double) return DoubleCellValue(value);
    if (value is num) return DoubleCellValue(value.toDouble());
    return TextCellValue(value.toString());
  }
}
