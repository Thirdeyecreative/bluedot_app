import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'tutorial_service.dart';

final tutorialServiceProvider = Provider<TutorialService>((ref) => TutorialService());

/// Holds widget [GlobalKey] targets for the interactive spotlight walkthrough
/// so targets are resolved dynamically from the live widget tree without
/// hardcoded coordinates.
class WalkthroughTargets {
  final GlobalKey greenLensKey = GlobalKey(debugLabel: 'walkthrough_green_lens');
  final GlobalKey ecoGardenKey = GlobalKey(debugLabel: 'walkthrough_eco_garden');
  final GlobalKey actionHubKey = GlobalKey(debugLabel: 'walkthrough_action_hub');
  final GlobalKey profileKey = GlobalKey(debugLabel: 'walkthrough_profile');
}

final walkthroughTargetsProvider = Provider<WalkthroughTargets>((ref) {
  return WalkthroughTargets();
});

/// Coordinates active overlays so multiple tutorials never overlap simultaneously.
class TutorialCoordinator extends Notifier<String?> {
  @override
  String? build() => null;

  bool get hasActiveOverlay => state != null;

  bool acquire(String tutorialId) {
    if (state != null && state != tutorialId) return false;
    state = tutorialId;
    return true;
  }

  void release(String tutorialId) {
    if (state == tutorialId) {
      state = null;
    }
  }
}

final tutorialCoordinatorProvider = NotifierProvider<TutorialCoordinator, String?>(
  TutorialCoordinator.new,
);

/// Incremented when the user taps "Replay Feature Walkthrough" from Help & Tutorials
/// so HomePage triggers the spotlight walkthrough without altering saved completion state.
class WalkthroughReplayNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void trigger() => state = state + 1;
}

final walkthroughReplayProvider = NotifierProvider<WalkthroughReplayNotifier, int>(
  WalkthroughReplayNotifier.new,
);
