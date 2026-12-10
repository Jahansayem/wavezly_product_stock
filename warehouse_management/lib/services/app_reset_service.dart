import 'package:wavezly/config/database_config.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/database/dao/customer_dao.dart';
import 'package:wavezly/database/dao/product_dao.dart';
import 'package:wavezly/services/business_profile_service.dart';
import 'package:wavezly/sync/connectivity_service.dart';
import 'package:wavezly/sync/sync_service.dart';

enum AppResetOutcome { done, offline, noShop, failed }

/// অ্যাপ রিসেট: erases all data of the active shop.
///
/// The server rows are soft-deleted (`reset_at` is stamped by the
/// `reset_business_data` RPC), so they stop syncing to every device of the
/// shop but stay recoverable by support. Then the local database is wiped.
///
/// It needs a connection: wiping only the local copy would bring the data
/// back on the next pull.
class AppResetService {
  AppResetService({
    SyncService? syncService,
    ConnectivityService? connectivity,
  })  : _sync = syncService ?? SyncService(),
        _connectivity = connectivity ?? ConnectivityService();

  final SyncService _sync;
  final ConnectivityService _connectivity;

  /// The words the user must type to confirm.
  static const List<String> confirmationWords = ['RESET', 'রিসেট'];

  static bool isConfirmationValid(String input) {
    final value = input.trim();
    return confirmationWords
        .any((word) => value.toUpperCase() == word.toUpperCase());
  }

  Future<AppResetOutcome> resetActiveShop() async {
    if (!await _connectivity.checkOnline()) return AppResetOutcome.offline;

    final businessId = await BusinessProfileService.instance.ensureResolved();
    if (businessId == null) return AppResetOutcome.noShop;

    _sync.stopPeriodicSync();
    await _sync.waitForIdle();
    try {
      await SupabaseConfig.client.rpc(
        'reset_business_data',
        params: {'p_business_id': businessId},
      );

      await DatabaseConfig.wipeBusinessData();

      final userId = SupabaseConfig.client.auth.currentUser?.id;
      if (userId != null) {
        await ProductDao().notifyProductsChanged(userId);
        await CustomerDao().notifyCustomersChanged(userId);
      }
      _sync.notifyDashboardRefreshFromRealtime();
      return AppResetOutcome.done;
    } catch (e) {
      print('AppResetService: reset failed: $e');
      return AppResetOutcome.failed;
    } finally {
      _sync.startPeriodicSync();
    }
  }
}
