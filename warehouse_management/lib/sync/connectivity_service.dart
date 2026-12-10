import 'dart:async';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../config/supabase_config.dart';
import 'realtime_service.dart';

class ConnectivityService {
  static final ConnectivityService _instance = ConnectivityService._internal();
  factory ConnectivityService() => _instance;
  ConnectivityService._internal();

  final Connectivity _connectivity = Connectivity();
  final _onlineController = StreamController<bool>.broadcast();
  bool _isOnline = true;
  StreamSubscription? _connectivitySubscription;

  Stream<bool> get onlineStream => _onlineController.stream;
  bool get isOnline => _isOnline;

  Future<void> initialize() async {
    // Check initial connectivity
    _isOnline = await _checkConnectivity();
    _onlineController.add(_isOnline);

    // Listen to connectivity changes
    _connectivitySubscription =
        _connectivity.onConnectivityChanged.listen((result) async {
      final wasOnline = _isOnline;
      _isOnline = _isConnected(result);

      if (wasOnline != _isOnline) {
        _onlineController.add(_isOnline);
        print('Connectivity changed: ${_isOnline ? 'ONLINE' : 'OFFLINE'}');

        // Trigger sync and re-subscribe to realtime when coming back online
        if (!wasOnline && _isOnline) {
          print(
              'Device back online - triggering sync and realtime re-subscribe');
          // Sync will be triggered by listeners
          // Re-subscribe to realtime (WebSocket may have dropped)
          final userId = SupabaseConfig.client.auth.currentUser?.id;
          if (userId != null) {
            RealtimeService().subscribe(userId);
          }
        }
      }
    });
  }

  Future<bool> _checkConnectivity() async {
    try {
      final result = await _connectivity.checkConnectivity();
      return _isConnected(result);
    } catch (e) {
      print('Error checking connectivity: $e');
      return false;
    }
  }

  bool _isConnected(ConnectivityResult result) {
    return result != ConnectivityResult.none;
  }

  Future<bool> checkOnline() async {
    return await _checkConnectivity();
  }

  /// True only when the server is actually reachable. [checkOnline] only
  /// tells whether a network interface is up, which is also true on Wi-Fi
  /// without internet.
  Future<bool> hasInternet({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    if (!await _checkConnectivity()) return false;
    try {
      final host = Uri.parse(SupabaseConfig.supabaseUrl).host;
      final result = await InternetAddress.lookup(host).timeout(timeout);
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  void dispose() {
    _connectivitySubscription?.cancel();
    _onlineController.close();
  }
}
