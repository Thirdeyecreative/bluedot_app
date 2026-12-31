import 'package:shared_preferences/shared_preferences.dart';

/// Versioned tutorial identifiers. Bump a version suffix (e.g. `_v2`)
/// whenever a tutorial changes enough to warrant showing again.
class TutorialKeys {
  TutorialKeys._();

  static const String appOnboarding = 'app_onboarding_v1';
  static const String featureWalkthrough = 'feature_walkthrough_v1';
  static const String greenLensTutorial = 'green_lens_tutorial_v1';
  static const String _pendingNewUserPrefix = 'pending_new_user_onboarding';
  static const String _pendingWalkthroughPrefix = 'pending_feature_walkthrough';
}

/// Persists tutorial completion states independently per authenticated user
/// using [SharedPreferences], so normal logout/login and app restarts preserve
/// completion and existing users are not forced through onboarding on update.
class TutorialService {
  final Map<String, bool> _pendingOnboardingCache = <String, bool>{};

  String _scopedKey(String tutorialKey, String userId) =>
      'tutorial_${tutorialKey}_$userId';

  String _pendingKey(String userId) =>
      '${TutorialKeys._pendingNewUserPrefix}_$userId';

  String _pendingWalkthroughKey(String userId) =>
      '${TutorialKeys._pendingWalkthroughPrefix}_$userId';

  /// Loads per-user pending onboarding state into memory for synchronous
  /// router redirect checks during cold start.
  Future<void> preloadUserState(String userId) async {
    if (userId.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final done =
        prefs.getBool(_scopedKey(TutorialKeys.appOnboarding, userId)) ?? false;
    final pending = !done && (prefs.getBool(_pendingKey(userId)) ?? false);
    _pendingOnboardingCache[userId] = pending;
  }

  /// Synchronous check used by GoRouter's redirect.
  bool isOnboardingPendingSync(String userId) {
    if (userId.isEmpty) return false;
    return _pendingOnboardingCache[userId] ?? false;
  }

  Future<bool> isCompleted(String tutorialKey, String userId) async {
    if (userId.isEmpty) return true;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_scopedKey(tutorialKey, userId)) ?? false;
  }

  Future<void> markCompleted(String tutorialKey, String userId) async {
    if (userId.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_scopedKey(tutorialKey, userId), true);
  }

  /// Marks a newly registered user who just completed `/complete-profile`
  /// as eligible for first-time onboarding. Existing users who never hit
  /// `/complete-profile` after updating will not have this flag set.
  Future<void> markEligibleForFirstTimeOnboarding(String userId) async {
    if (userId.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final alreadyDone =
        prefs.getBool(_scopedKey(TutorialKeys.appOnboarding, userId)) ?? false;
    if (!alreadyDone) {
      _pendingOnboardingCache[userId] = true;
      await prefs.setBool(_pendingKey(userId), true);
    }
  }

  Future<bool> shouldShowOnboarding(String userId) async {
    if (userId.isEmpty) return false;
    final prefs = await SharedPreferences.getInstance();
    final done =
        prefs.getBool(_scopedKey(TutorialKeys.appOnboarding, userId)) ?? false;
    if (done) {
      _pendingOnboardingCache[userId] = false;
      return false;
    }
    final pending = prefs.getBool(_pendingKey(userId)) ?? false;
    _pendingOnboardingCache[userId] = pending;
    return pending;
  }

  Future<void> clearPendingOnboarding(String userId) async {
    if (userId.isEmpty) return;
    _pendingOnboardingCache[userId] = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pendingKey(userId));
  }

  /// Marks the feature walkthrough eligible after first-time onboarding finishes.
  Future<void> markFeatureWalkthroughEligible(String userId) async {
    if (userId.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final done =
        prefs.getBool(_scopedKey(TutorialKeys.featureWalkthrough, userId)) ??
            false;
    if (!done) {
      await prefs.setBool(_pendingWalkthroughKey(userId), true);
    }
  }

  Future<bool> shouldAutoStartFeatureWalkthrough(String userId) async {
    if (userId.isEmpty) return false;
    final prefs = await SharedPreferences.getInstance();
    final done =
        prefs.getBool(_scopedKey(TutorialKeys.featureWalkthrough, userId)) ??
            false;
    if (done) return false;
    return prefs.getBool(_pendingWalkthroughKey(userId)) ?? false;
  }

  Future<void> clearPendingFeatureWalkthrough(String userId) async {
    if (userId.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pendingWalkthroughKey(userId));
  }
}
