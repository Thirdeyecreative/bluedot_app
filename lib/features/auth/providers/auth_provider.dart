import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;
import '../../../core/services/push_notification_service.dart';
import '../../../core/services/storage_service.dart';
import '../data/auth_repository.dart';
import '../models/user_model.dart';


// True if a valid token exists AND the backend profile was fetched successfully
final authStateProvider = FutureProvider<bool>((ref) async {
  final user = await ref.watch(authRepositoryProvider).getSavedUser();
  if (user == null && supabase.Supabase.instance.client.auth.currentSession != null) {
    // If the repository specifically returned null (not a network error, but a 401/404),
    // we sign out to clear the bad session.
    await supabase.Supabase.instance.client.auth.signOut();
  }
  ref.read(currentUserProvider.notifier).set(user);
  if (user != null) {
    // Initialize push notification service & sync device token with backend
    ref.read(pushNotificationServiceProvider).initialize(requestPermission: true);
  }
  return user != null;
});

// The current logged-in user state
final currentUserProvider = NotifierProvider<CurrentUserNotifier, AppUser?>(CurrentUserNotifier.new);

class CurrentUserNotifier extends Notifier<AppUser?> {
  @override
  AppUser? build() => null;
  void set(AppUser? user) => state = user;

  void update({String? fullName, String? email, String? city, String? panNumber}) {
    final current = state;
    if (current == null) return;
    state = current.copyWith(fullName: fullName, email: email, city: city, panNumber: panNumber);
  }
}

// Auth actions notifier
final authNotifierProvider = NotifierProvider<AuthNotifier, AsyncValue<void>>(AuthNotifier.new);

class AuthNotifier extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() {
    // Listen to Supabase auth state changes to auto-refresh session state
    supabase.Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == supabase.AuthChangeEvent.signedOut) {
        ref.read(currentUserProvider.notifier).set(null);
        ref.invalidate(authStateProvider);
      } else if (data.event == supabase.AuthChangeEvent.signedIn) {
        ref.invalidate(authStateProvider);
      }
    });
    return const AsyncValue.data(null);
  }

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  Future<void> sendOtp(String phone) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _repo.sendOtp(phone));
  }

  Future<AppUser?> verifyOtp({required String phone, required String otp}) async {
    state = const AsyncValue.loading();
    AppUser? user;
    state = await AsyncValue.guard(() async {
      user = await _repo.verifyOtp(phone: phone, otp: otp);
      ref.read(currentUserProvider.notifier).set(user);
      if (user != null) {
        await ref.read(pushNotificationServiceProvider).initialize(requestPermission: true);
      }
    });
    return user;
  }

  Future<void> updateProfile({
    required String fullName,
    required String email,
    required String city,
    List<int>? avatarBytes,
    String? avatarName,
  }) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      // Upload first so saving the name cannot complete onboarding without a photo.
      if (avatarBytes != null && avatarName != null) {
        await _repo.uploadInitialAvatar(avatarBytes, avatarName);
      }
      final user = await _repo.updateProfile(
        fullName: fullName,
        email: email,
        city: city,
      );
      ref.read(currentUserProvider.notifier).set(user);
    });
  }

  Future<void> updatePreferences(Map<String, dynamic> preferences) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final user = await _repo.updatePreferences(preferences);
      ref.read(currentUserProvider.notifier).set(user);
    });
  }

  Future<void> uploadAvatar(File file) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final user = await _repo.uploadAvatar(file);
      ref.read(currentUserProvider.notifier).set(user);
    });
  }

  Future<AppUser?> refreshProfile() async {
    try {
      final user = await _repo.fetchCurrentUser();
      ref.read(currentUserProvider.notifier).set(user);
      return user;
    } catch (_) {
      return null;
    }
  }

  Future<void> signOut() async {
    await ref.read(pushNotificationServiceProvider).clearTokenOnLogout();
    await _repo.signOut();
  }

  /// Permanently deletes the user's account and cleans up all local state.
  ///
  /// Cleanup order matters:
  ///   1. Clear FCM token from backend (requires a valid auth session)
  ///   2. Delete the account on the server + sign out of Supabase
  ///   3. Wipe local secure storage (tokens, cached user info)
  ///   4. Clear in-memory user state
  ///   5. Force auth-state re-evaluation → redirects to login
  ///
  /// Throws on failure so the caller (settings page) can show its own error UI.
  /// Does NOT set global loading state — the page handles its own loading UX.
  Future<void> deleteAccount() async {
    // 1. Clear FCM token BEFORE account deletion (needs valid auth session)
    await ref.read(pushNotificationServiceProvider).clearTokenOnLogout();

    // 2. Delete the account on the backend + best-effort Supabase sign-out
    await _repo.deleteProfile();

    // 3. Wipe all local secure storage (auth_token, user_phone, user_name)
    await ref.read(storageServiceProvider).clearAll();

    // 4. Clear in-memory user state
    ref.read(currentUserProvider.notifier).set(null);

    // 5. Force auth state re-evaluation → redirects to login
    ref.invalidate(authStateProvider);
  }
}

