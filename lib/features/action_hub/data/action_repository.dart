import '../models/donation_policy.dart';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/api_config.dart';
import '../../../core/services/api_client.dart';
import '../../../core/services/foreground_location.dart';
import '../models/event_model.dart';

final actionRepositoryProvider = Provider<ActionRepository>((ref) {
  return ActionRepository(ref.watch(apiClientProvider));
});

class ActionRepository {
  final ApiClient _api;

  ActionRepository(this._api);

  // ── Events ──────────────────────────────────────────────────────────────────

  Future<List<PlantationEvent>> fetchEvents() async {
    final data = await _api.get(ApiConfig.appEvents);
    final list = data as List<dynamic>? ?? [];
    return list.map((e) => PlantationEvent.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<PlantationEvent> fetchEventById(String id) async {
    final data = await _api.get(ApiConfig.appEventDetail(id));
    return PlantationEvent.fromJson(data as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> rsvpEvent(String eventId) async {
    final data = await _api.post(ApiConfig.appEventRsvp(eventId), body: {});
    return (data as Map<String, dynamic>?) ?? {};
  }

  Future<void> cancelRsvp(String eventId) async {
    await _api.delete(ApiConfig.appEventRsvp(eventId));
  }

  Future<Map<String, dynamic>> volunteerForEvent(String eventId) async {
    final data = await _api.post(
      ApiConfig.appEventVolunteer(eventId),
      body: {},
    );
    return (data as Map<String, dynamic>?) ?? {};
  }

  Future<void> cancelVolunteer(String eventId) async {
    await _api.delete(ApiConfig.appEventVolunteer(eventId));
  }

  Future<Map<String, dynamic>> checkInEvent(
    String eventId,
    String token,
  ) async {
    final location = await _volunteerLocation(eventId);
    final data = await _api.post(
      ApiConfig.appEventCheckin,
      body: {'event_id': eventId, 'token': token, if (location != null) 'location': location},
    );
    return (data as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> checkOutEvent(String eventId) async {
    final location = await _volunteerLocation(eventId);
    final data = await _api.post(
      ApiConfig.appEventCheckout,
      body: {'event_id': eventId, if (location != null) 'location': location},
    );
    return (data as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, Object>?> _volunteerLocation(String eventId) async {
    final event = await fetchEventById(eventId);
    if (!event.volunteerLocationRequired || !event.isUserVolunteered) return null;
    return locationEvidence(await captureForegroundLocation());
  }

  Future<DonationPolicy> fetchDonationPolicy() async {
    final data = await _api.get(ApiConfig.donationPolicy, requireAuth: false);
    return DonationPolicy.fromJson(data as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> initiateDonation({
    required int amount,
    String? campaignId,
    String? eventId,
    String? pan,
    String? donorName,
    String? occasionText,
  }) async {
    final body = <String, dynamic>{
      'amount': amount,
      'donation_type': campaignId != null ? 'campaign' : eventId != null ? 'plantation_drive' : 'general',
    };
    if (campaignId != null && campaignId.isNotEmpty) body['campaign_id'] = campaignId;
    if (eventId != null && eventId.isNotEmpty) body['event_id'] = eventId;
    if (pan != null && pan.isNotEmpty) body['pan_number'] = pan;
    if (donorName != null && donorName.isNotEmpty) body['donor_name'] = donorName;
    if (occasionText != null && occasionText.isNotEmpty) body['occasion_text'] = occasionText;

    final data = await _api.post(
      ApiConfig.initiateDonation,
      body: body,
      requireAuth: true,
    );
    return (data as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> verifyDonation(String orderId) async {
    final body = <String, dynamic>{'order_id': orderId};
    final data = await _api.post(
      ApiConfig.verifyDonation,
      body: body,
      requireAuth: true,
    );
    return (data as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> donateForCampaign(
    String campaignId,
    int amount, {
    String? pan,
  }) async {
    final body = <String, dynamic>{'amount': amount, 'campaign_id': campaignId};
    if (pan != null && pan.isNotEmpty) body['pan_number'] = pan;
    final data = await _api.post(
      ApiConfig.donations,
      body: body,
      requireAuth: true,
    );
    return (data as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> donateForEvent(
    String eventId,
    int amount, {
    String? pan,
  }) async {
    final body = <String, dynamic>{'amount': amount};
    if (pan != null && pan.isNotEmpty) body['pan'] = pan;
    final data = await _api.post(
      ApiConfig.appEventDonate(eventId),
      body: body,
      requireAuth: true,
    );
    return (data as Map<String, dynamic>?) ?? {};
  }

  // ── Site Suggestions ────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> suggestSite({
    required String description,
    required double lat,
    required double lng,
    String siteType = 'plantation',
    List<File> images = const [],
  }) async {
    final response = await _api.multipartPost(
      ApiConfig.suggestions,
      fields: {
        'description': description,
        'lat': lat.toString(),
        'lng': lng.toString(),
        'site_type': siteType,
      },
      files: images,
      fileField: 'images',
    );
    return (response as Map<String, dynamic>?) ?? <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> fetchCommunitySuggestions({
    double? lat,
    double? lng,
    double? radiusKm,
    String? siteType,
  }) async {
    final query = <String, String>{
      if (lat != null) 'lat': lat.toString(),
      if (lng != null) 'lng': lng.toString(),
      if (radiusKm != null) 'radius_km': radiusKm.toString(),
      if (siteType != null && siteType.isNotEmpty) 'site_type': siteType,
      'limit': '30',
    };
    final response = await _api.get(ApiConfig.communitySuggestions, query: query);
    if (response is Map<String, dynamic> && response['items'] is List) {
      return List<Map<String, dynamic>>.from(response['items']);
    }
    return [];
  }
}
