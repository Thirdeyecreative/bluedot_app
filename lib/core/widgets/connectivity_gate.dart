import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/connectivity_service.dart';
import '../../features/home/providers/home_provider.dart';
import 'no_internet_page.dart';

/// Wraps the entire app in MaterialApp.builder to seamlessly display the NoInternetPage
/// whenever the connection drops, and automatically restores the underlying view with
/// 100% of user state preserved once the connection is restored.
class ConnectivityGate extends ConsumerWidget {
  final Widget child;

  const ConnectivityGate({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOnline = ref.watch(connectivityProvider);

    // When the connection comes back on its own, reload home content that
    // failed while offline; otherwise Home stays empty until a manual pull.
    // Only failed providers are reloaded, so the Retry button (which already
    // reloads them) does not cause a second fetch.
    ref.listen<bool>(connectivityProvider, (previous, next) {
      if (previous == false && next) {
        if (ref.read(homeFeedProvider).hasError) ref.invalidate(homeFeedProvider);
        if (ref.read(blogsProvider).hasError) ref.invalidate(blogsProvider);
      }
    });

    return Stack(
      children: [
        child,
        if (!isOnline)
          const Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: NoInternetPage(isOverlay: true),
            ),
          ),
      ],
    );
  }
}
