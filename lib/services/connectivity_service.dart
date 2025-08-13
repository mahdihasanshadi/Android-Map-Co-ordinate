import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';

class ConnectivityService {
  static final ConnectivityService _instance = ConnectivityService._internal();
  factory ConnectivityService() => _instance;
  ConnectivityService._internal();

  final Connectivity _connectivity = Connectivity();
  StreamSubscription<ConnectivityResult>? _subscription;
  ConnectivityResult _currentStatus = ConnectivityResult.none;

  ConnectivityResult get currentStatus => _currentStatus;
  bool get isConnected => _currentStatus != ConnectivityResult.none;

  Future<void> initialize() async {
    _currentStatus = await _connectivity.checkConnectivity();

    _subscription = _connectivity.onConnectivityChanged.listen((result) {
      _currentStatus = result;
      print('Connectivity changed: $result');
    });
  }

  void dispose() {
    _subscription?.cancel();
  }

  Future<bool> checkConnectivity() async {
    final result = await _connectivity.checkConnectivity();
    _currentStatus = result;
    return result != ConnectivityResult.none;
  }
}
