import 'package:sqflite/sqflite.dart';
import 'package:wavezly/config/database_config.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/database/dao/customer_dao.dart';
import 'package:wavezly/database/dao/product_dao.dart';
import 'package:wavezly/services/business_profile_service.dart';
import 'package:wavezly/sync/connectivity_service.dart';
import 'package:wavezly/sync/sync_service.dart';

enum ShopSwitchOutcome { switched, alreadyActive, offline, failed }

/// দোকান পরিবর্তন: moves the app to another shop's data.
///
/// 1. Push the current shop's pending changes (they live in its own DB's
///    sync queue and would otherwise wait until the user switches back).
/// 2. Mark the target shop active and open its SQLite file.
/// 3. Pull the target shop's data.
class ShopSwitchService {
  ShopSwitchService._();

  static final ShopSwitchService instance = ShopSwitchService._();

  final SyncService _sync = SyncService();
  final ConnectivityService _connectivity = ConnectivityService();

  Future<ShopSwitchOutcome> switchTo(BusinessProfile target) async {
    final profiles = BusinessProfileService.instance;
    await profiles.ensureResolved();
    if (profiles.activeBusinessId == target.id) {
      return ShopSwitchOutcome.alreadyActive;
    }
    // The first pull of a shop needs the server; refuse rather than show an
    // empty shop that silently fills in later.
    if (!await _connectivity.checkOnline()) return ShopSwitchOutcome.offline;

    final previousId = profiles.activeBusinessId;
    final previousName = profiles.activeShopName ?? '';
    var activated = false;
    _sync.stopPeriodicSync();
    await _sync.waitForIdle();
    try {
      await _sync.syncAll();

      await profiles.setActive(target);
      activated = true;
      await DatabaseConfig.switchBusiness();
      await _cacheShopName(target.shopName);

      await _sync.syncAll();
      await _notifyDaos();
      _sync.notifyDashboardRefreshFromRealtime();
      return ShopSwitchOutcome.switched;
    } catch (e) {
      print('ShopSwitchService: switch failed: $e');
      if (activated && previousId != null) {
        // Go back to the shop that was open so the app keeps working.
        try {
          await profiles.setActive(BusinessProfile(
            id: previousId,
            userId: target.userId,
            shopName: previousName,
          ));
          await DatabaseConfig.switchBusiness();
        } catch (restoreError) {
          print('ShopSwitchService: restore failed: $restoreError');
        }
      }
      return ShopSwitchOutcome.failed;
    } finally {
      _sync.startPeriodicSync();
    }
  }

  /// Creates a shop and switches to it.
  Future<ShopSwitchOutcome> createAndSwitch(String shopName) async {
    if (!await _connectivity.checkOnline()) return ShopSwitchOutcome.offline;
    final profile = await BusinessProfileService.instance.createProfile(shopName);
    return switchTo(profile);
  }

  Future<void> _cacheShopName(String shopName) async {
    try {
      await DatabaseConfig.database.insert(
        'app_settings',
        {'key': 'shop_name', 'value': shopName},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {}
  }

  Future<void> _notifyDaos() async {
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return;
    await ProductDao().notifyProductsChanged(userId);
    await ProductDao().notifyGroupsChanged(userId);
    await CustomerDao().notifyCustomersChanged(userId);
  }
}
