import 'package:bluedot_app/core/services/connectivity_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Scripted probes, no listeners, no delay between confirmation probes.
class _ScriptedConnectivity extends ConnectivityNotifier {
  _ScriptedConnectivity(this.results);
  final List<bool> results;
  int probes = 0;

  @override
  bool build() => true;

  @override
  Duration get confirmDelay => Duration.zero;

  @override
  Future<bool> probeOnce() async => results[probes++];
}

(ProviderContainer, _ScriptedConnectivity) _setUp(List<bool> results) {
  final notifier = _ScriptedConnectivity(results);
  final container = ProviderContainer(
    overrides: [connectivityProvider.overrideWith(() => notifier)],
  );
  addTearDown(container.dispose);
  container.read(connectivityProvider);
  return (container, notifier);
}

void main() {
  test('one failed probe does not show the offline screen', () async {
    final (container, notifier) = _setUp([false, true]);
    expect(await notifier.checkConnection(), isTrue);
    expect(container.read(connectivityProvider), isTrue);
    expect(notifier.probes, 2);
  });

  test('two failed probes in a row go offline', () async {
    final (container, notifier) = _setUp([false, false]);
    expect(await notifier.checkConnection(), isFalse);
    expect(container.read(connectivityProvider), isFalse);
  });

  test('one successful probe brings the app back online', () async {
    final (container, notifier) = _setUp([false, false, true]);
    await notifier.checkConnection();
    expect(container.read(connectivityProvider), isFalse);
    expect(await notifier.checkConnection(), isTrue);
    expect(container.read(connectivityProvider), isTrue);
    expect(notifier.probes, 3);
  });

  test('a burst of failed API calls shares one check', () async {
    final (_, notifier) = _setUp([true]);
    notifier.reportNetworkFailure();
    notifier.reportNetworkFailure();
    await notifier.checkConnection();
    expect(notifier.probes, 1);
  });

  test('checkConnection(updateState: false) only reports', () async {
    final (container, notifier) = _setUp([false, false]);
    expect(await notifier.checkConnection(updateState: false), isFalse);
    expect(container.read(connectivityProvider), isTrue);
  });
}
