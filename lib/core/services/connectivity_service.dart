import 'dart:async';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/api_config.dart';

/// Whether the device has working internet. `false` shows the full-screen
/// "No internet" overlay, so going offline needs confirmation and coming back
/// online does not:
///
/// * Offline only after two probes fail [_confirmDelay] apart. Single probes
///   fail on healthy networks: Wi-Fi/mobile handover (Android briefly reports
///   no network), the radio waking after the app resumes, slow DNS, or a
///   cold-starting server.
/// * Online as soon as one probe succeeds.
/// * Re-checked every [_pollInterval], when the network changes, when the app
///   returns to the foreground, and after a failed API call.
class ConnectivityNotifier extends Notifier<bool> {
  static const _pollInterval = Duration(seconds: 20);
  static const _confirmDelay = Duration(seconds: 3);
  static const _dnsTimeout = Duration(seconds: 5);
  // Long enough for a Cloud Run cold start, which can take ~11 s.
  static const _healthTimeout = Duration(seconds: 12);

  Connectivity? _connectivity;
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Timer? _periodicTimer;
  AppLifecycleListener? _lifecycle;
  Future<bool>? _inFlight;

  @override
  bool build() {
    _connectivity = Connectivity();

    // Every network change is verified; a momentary "none" during handover
    // does not flip the app offline on its own.
    _subscription = _connectivity!.onConnectivityChanged.listen((_) => checkConnection());

    // Catches captive portals and dead Wi-Fi that report as connected.
    _periodicTimer = Timer.periodic(_pollInterval, (_) => checkConnection());

    // Timers pause while the app is in the background, so the state can be
    // stale on return; check straight away.
    _lifecycle = AppLifecycleListener(onResume: checkConnection);

    ref.onDispose(() {
      _subscription?.cancel();
      _periodicTimer?.cancel();
      _lifecycle?.dispose();
    });

    Future.microtask(checkConnection);

    // Assume online at startup so the overlay never flashes before the first probe.
    return true;
  }

  /// Checks for working internet. Concurrent callers share one probe, so a
  /// burst of failed API calls does not start a burst of checks.
  /// [updateState]: if false, only reports reachability without changing [state].
  Future<bool> checkConnection({bool updateState = true}) async {
    final probe = _inFlight ??= _probeConfirmed().whenComplete(() => _inFlight = null);
    final online = await probe;
    if (updateState && state != online) state = online;
    return online;
  }

  /// Explicitly sets the online/offline state.
  void setOnline(bool online) {
    if (state != online) state = online;
  }

  /// Called when an HTTP or socket failure occurs. Verifies reachability
  /// (with confirmation) before showing the offline overlay, so one slow or
  /// failed request never locks the app.
  void reportNetworkFailure() {
    checkConnection();
  }

  /// Pause between the two probes that must both fail to go offline.
  @visibleForTesting
  Duration get confirmDelay => _confirmDelay;

  Future<bool> _probeConfirmed() async {
    if (await probeOnce()) return true;
    await Future<void>.delayed(confirmDelay);
    return probeOnce();
  }

  /// One reachability probe. Overridden in tests.
  @visibleForTesting
  Future<bool> probeOnce() async {
    try {
      final results = await _connectivity?.checkConnectivity();
      if (results == null ||
          results.isEmpty ||
          (results.length == 1 && results.first == ConnectivityResult.none)) {
        return false;
      }
      // Two independent DNS names: either resolving proves the network works.
      final apiHost = Uri.tryParse(ApiConfig.baseUrl)?.host ?? '';
      final hosts = {'google.com', if (apiHost.isNotEmpty) apiHost};
      if (await _anyResolves(hosts)) return true;
      // DNS can be blocked or slow on some networks; try reaching our server.
      final health = await ApiConfig.checkServerHealthDetails(null, _healthTimeout);
      return health.isHealthy;
    } catch (_) {
      return false;
    }
  }

  /// True as soon as any host resolves; false only when all fail or time out.
  Future<bool> _anyResolves(Set<String> hosts) {
    final done = Completer<bool>();
    var pending = hosts.length;
    for (final host in hosts) {
      InternetAddress.lookup(host).timeout(_dnsTimeout).then(
        (r) {
          if (r.isNotEmpty && r.first.rawAddress.isNotEmpty && !done.isCompleted) {
            done.complete(true);
          } else if (--pending == 0 && !done.isCompleted) {
            done.complete(false);
          }
        },
        onError: (_) {
          if (--pending == 0 && !done.isCompleted) done.complete(false);
        },
      );
    }
    return done.future;
  }
}

/// Provides whether the device currently has active internet (true = online, false = offline)
final connectivityProvider = NotifierProvider<ConnectivityNotifier, bool>(ConnectivityNotifier.new);
