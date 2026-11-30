import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/api_client.dart';
import '../services/supabase_auth_service.dart';
import '../models/user_model.dart';
import '../../../core/config/api_config.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.watch(apiClientProvider),
    SupabaseAuthService(),
  );
});

class AuthRepository {
  final ApiClient _apiClient;
  final SupabaseAuthService _supabaseAuth;

  AuthRepository(this._apiClient, this._supabaseAuth);

  Future<void> sendOtp(String phone) async {
    await _supabaseAuth.sendOtp(phone);
  }

  Future<AppUser> verifyOtp({required String phone, required String otp}) async {
    final response = await _supabaseAuth.verifyOtp(phone, otp);
    if (response.session == null) {
      throw Exception("Verification failed. No session returned.");
    }
    return await fetchCurrentUser();
  }

  Future<AppUser> fetchCurrentUser() async {
    // Assuming GET /api/v1/app/profile returns the current user profile.
    // The ApiClient automatically injects the Supabase session token.
    final res = await _apiClient.get(ApiConfig.userProfile, requireAuth: true);
    return AppUser.fromJson(res['data'] ?? res);
  }

  Future<AppUser> updateProfile({
    required String fullName,
    required String email,
    required String city,
  }) async {
    await _apiClient.put(
      ApiConfig.userProfile,
      data: {
        'full_name': fullName,
        'email': email,
        'city': city,
      },
      requireAuth: true,
    );
    return await fetchCurrentUser();
  }

  Future<Map<String, dynamic>> startPanVerification({required bool replace}) async {
    final result = await _apiClient.post(
      '${ApiConfig.userProfile}/pan/verification/start?replace=$replace', requireAuth: true,
    );
    return Map<String, dynamic>.from(result as Map);
  }

  Future<bool> finishPanVerification() async {
    final result = await _apiClient.post('${ApiConfig.userProfile}/pan/verification/finish', requireAuth: true);
    return result['status'] == 'verified';
  }

  Future<AppUser> updatePreferences(Map<String, dynamic> preferences) async {
    await _apiClient.put(
      ApiConfig.userProfile,
      data: {
        'preferences': preferences,
      },
      requireAuth: true,
    );
    return await fetchCurrentUser();
  }

  Future<void> uploadInitialAvatar(List<int> bytes, String filename) async {
    await _apiClient.multipartPost(
      '${ApiConfig.userProfile}/avatar',
      fields: {},
      fileBytes: bytes,
      filename: filename,
      fileField: 'file',
    );
  }

  Future<AppUser> uploadAvatar(File file) async {
    await _apiClient.multipartPost(
      '${ApiConfig.userProfile}/avatar',
      fields: {},
      files: [file],
      fileField: 'file',
      requireAuth: true,
    );
    return await fetchCurrentUser();
  }

  Future<AppUser?> getSavedUser() async {
    if (_supabaseAuth.currentSession == null) return null;
    try {
      return await fetchCurrentUser();
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 404) {
        return null; // Session invalid or user deleted
      }
      rethrow; // Network error or 500 server error
    } catch (e) {
      rethrow; // Any other unexpected error
    }
  }

  Future<void> signOut() async {
    await _supabaseAuth.signOut();
  }

  /// Deletes the user's profile on the backend, then signs out of Supabase.
  ///
  /// The Supabase sign-out is wrapped in a try-catch because the server-side
  /// deletion is the critical operation. If the DELETE succeeds but sign-out
  /// fails (e.g. a network blip), the caller still clears local storage and
  /// in-memory state, preventing a zombie session.
  Future<void> deleteProfile() async {
    await _apiClient.delete(ApiConfig.userProfile, requireAuth: true);
    try {
      await signOut();
    } catch (_) {
      // Server-side deletion already succeeded — swallow sign-out errors.
      // The caller (AuthNotifier.deleteAccount) handles local cleanup.
    }
  }
}

