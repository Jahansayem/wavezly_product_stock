import 'package:shared_preferences/shared_preferences.dart';
import 'package:wavezly/config/database_config.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/services/dashboard_service.dart';
import 'package:wavezly/services/training_booking_service.dart';
import 'package:wavezly/services/user_service.dart';

/// The getting-started steps shown on Home, in carousel order.
/// [trainingCall] ("যোগাযোগ করুন › স্লট বুক করুন") comes first, so a new
/// shop sees the offer of a guided call before anything else.
enum OnboardingStep {
  trainingCall,
  firstProduct,
  firstSale,
  firstDue,
  shopProfile,
  backup,
}

/// Which [OnboardingStep]s are done, computed from the user's real data.
class OnboardingProgress {
  const OnboardingProgress(this.done);

  final Set<OnboardingStep> done;

  /// 0–100, rounded.
  int get percent => percentFor(done);

  bool get isComplete => percent >= 100;

  /// The steps still to do, in carousel order.
  List<OnboardingStep> get remaining =>
      OnboardingStep.values.where((s) => !done.contains(s)).toList();

  static int percentFor(Set<OnboardingStep> done) =>
      (done.length * 100 / OnboardingStep.values.length).round();
}

/// Reads the onboarding steps from local SQLite and the cached profile.
class OnboardingProgressService {
  OnboardingProgressService({
    DashboardService? dashboardService,
    UserService? userService,
    TrainingBookingService? trainingBookingService,
  })  : _dashboardService = dashboardService ?? DashboardService(),
        _userService = userService ?? UserService(),
        _trainingBookingService =
            trainingBookingService ?? TrainingBookingService();

  final DashboardService _dashboardService;
  final UserService _userService;
  final TrainingBookingService _trainingBookingService;

  Future<OnboardingProgress> load() async {
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return const OnboardingProgress({});

    final done = <OnboardingStep>{};
    if (await _hasBookedTrainingCall()) done.add(OnboardingStep.trainingCall);
    if (await _hasRow('products', userId)) {
      done.add(OnboardingStep.firstProduct);
    }
    if (await _hasRow('sales', userId)) done.add(OnboardingStep.firstSale);
    if (await _hasRow('customer_transactions', userId)) {
      done.add(OnboardingStep.firstDue);
    }
    if (await _hasShopProfile(userId)) done.add(OnboardingStep.shopProfile);
    if (await _dashboardService.getLastBackupTime() != null) {
      done.add(OnboardingStep.backup);
    }
    return OnboardingProgress(done);
  }

  /// Done once any training call was booked. Bounded: it can hit the network.
  Future<bool> _hasBookedTrainingCall() async {
    try {
      return await _trainingBookingService
          .hasEverBooked()
          .timeout(const Duration(seconds: 4));
    } catch (_) {
      return false;
    }
  }

  Future<bool> _hasRow(String table, String userId) async {
    try {
      final rows = await DatabaseConfig.database.rawQuery(
        'SELECT 1 FROM $table WHERE user_id = ? AND deleted_at IS NULL LIMIT 1',
        [userId],
      );
      return rows.isNotEmpty;
    } catch (_) {
      return false;
    }
  }


  /// The shop profile counts as set once an address is saved (the phone is
  /// always known from sign-in, so it proves nothing). The profile lookup can
  /// hit the network, so it is bounded, and a "done" answer is remembered.
  Future<bool> _hasShopProfile(String userId) async {
    final key = 'onboarding_shop_profile_done_$userId';
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(key) ?? false) return true;
      final profile = await _userService
          .getCurrentUserProfile()
          .timeout(const Duration(seconds: 4));
      final done = (profile?.address ?? '').trim().isNotEmpty;
      if (done) await prefs.setBool(key, true);
      return done;
    } catch (_) {
      return false;
    }
  }
}
