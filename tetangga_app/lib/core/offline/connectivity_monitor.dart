import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Monitors network connectivity and exposes a stream of online/offline status.
///
/// Uses the `connectivity_plus` package to detect connectivity changes.
/// When connectivity is restored, downstream consumers (like the OfflineQueue)
/// can trigger a flush of pending operations.
class ConnectivityMonitor {
  final Connectivity _connectivity;
  final StreamController<bool> _controller = StreamController<bool>.broadcast();

  bool _lastKnownStatus = true;
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  ConnectivityMonitor({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  /// Stream that emits `true` when online, `false` when offline.
  Stream<bool> get isOnline => _controller.stream;

  /// The last known connectivity status.
  bool get currentStatus => _lastKnownStatus;

  /// Start monitoring connectivity changes.
  ///
  /// Call this once during app initialization.
  void start() {
    _subscription = _connectivity.onConnectivityChanged.listen(
      _handleConnectivityChange,
    );

    // Check initial status
    _connectivity.checkConnectivity().then(_handleConnectivityChange);
  }

  void _handleConnectivityChange(List<ConnectivityResult> results) {
    final isConnected = results.any(
      (r) => r != ConnectivityResult.none,
    );

    if (isConnected != _lastKnownStatus) {
      _lastKnownStatus = isConnected;
      _controller.add(isConnected);
    }
  }

  /// Stop monitoring and release resources.
  void dispose() {
    _subscription?.cancel();
    _controller.close();
  }
}
