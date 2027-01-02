import 'dart:convert';
import 'dart:io';
import 'package:geolocator/geolocator.dart';
import '../../../core/services/foreground_location.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/api_config.dart';
import '../../../core/services/api_client.dart';
import '../models/identification_session_model.dart';
import '../models/scan_result_model.dart';

final scannerRepositoryProvider = Provider<ScannerRepository>((ref) {
  return ScannerRepository(ref.watch(apiClientProvider));
});

class MapTreesResult {
  final List<ScanHistoryItem> trees;
  final int totalCount;
  final int userTreesCount;

  const MapTreesResult({
    required this.trees,
    required this.totalCount,
    this.userTreesCount = 0,
  });
}

class ScanHistoryPage {
  static const pageSize = 10;

  final List<ScanHistoryItem> items;
  final bool hasMore;

  const ScanHistoryPage({required this.items, required this.hasMore});
}

class ScannerRepository {
  final ApiClient _api;
  ScannerRepository(this._api);

  String get _sessionsBase =>
      ApiConfig.scan.replaceFirst('/scan', '/identification-sessions');

  Future<IdentificationSession> createIdentificationSession({
    required List<CapturedTreePhoto> photos,
    required String idempotencyKey,
  }) async {
    final captureMeta = [for (final p in photos) p.toMetadataJson()];
    final hasAnyCategory = photos.any((p) => p.category != null);
    final json = await _api.multipartPost(
      _sessionsBase,
      fields: {
        'capture_metadata': jsonEncode(captureMeta),
      },
      repeatedFields: hasAnyCategory
          ? [for (final p in photos) MapEntry('categories', p.category?.id ?? 'unspecified')]
          : const [],
      files: [for (final p in photos) p.file],
      fileField: 'images',
      extraHeaders: {'Idempotency-Key': idempotencyKey},
      timeout: const Duration(seconds: 60),
    );
    return IdentificationSession.fromJson(json as Map<String, dynamic>);
  }

  Future<IdentificationSession> getIdentificationSession(String sessionId) async {
    final json = await _api.get('$_sessionsBase/$sessionId');
    return IdentificationSession.fromJson(json as Map<String, dynamic>);
  }

  Future<List<IdentificationSession>> fetchActiveIdentificationSessions() async {
    final json = await _api.get('$_sessionsBase/active') as Map<String, dynamic>;
    final items = json['items'] as List<dynamic>? ?? const [];
    return items
        .map((e) => IdentificationSession.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<IdentificationSession> retryIdentificationSession(String sessionId) async {
    final json = await _api.post(
      '$_sessionsBase/$sessionId/retry',
      timeout: const Duration(seconds: 60),
    );
    return IdentificationSession.fromJson(json as Map<String, dynamic>);
  }

  Future<void> cancelIdentificationSession(String sessionId) async {
    await _api.post('$_sessionsBase/$sessionId/cancel');
  }

  /// Phase 4 single-identification save: reuses persisted photos and AI result
  /// from an `identified` session (0 re-uploads, 0 second AI calls).
  Future<ScanResult> scanTreeFromSession({
    required String identificationId,
    required Position location,
    String? notes,
    double? heightM,
    double? girthCm,
    String? healthStatus,
  }) async {
    final fields = <String, String>{
      'identification_id': identificationId,
      'lat': location.latitude.toString(),
      'lng': location.longitude.toString(),
      for (final entry in locationEvidence(location).entries)
        if (entry.key != 'latitude' && entry.key != 'longitude')
          entry.key: entry.value.toString(),
    };
    if (notes != null && notes.trim().isNotEmpty) {
      fields['notes'] = notes.trim();
    }
    if (heightM != null && heightM > 0) {
      fields['height_m'] = heightM.toString();
    }
    if (girthCm != null && girthCm > 0) {
      fields['girth_cm'] = girthCm.toString();
    }
    if (healthStatus != null && healthStatus.trim().isNotEmpty) {
      fields['health_status'] = healthStatus.trim();
    }
    final json = await _api.multipartPost(
      ApiConfig.scan,
      fields: fields,
      timeout: const Duration(seconds: 30),
    );
    return ScanResult.fromJson(json as Map<String, dynamic>);
  }

  Future<ScanResult> identifyTree({required List<File> images}) async {
    final endpoint = ApiConfig.scan.replaceFirst('/scan', '/identify');
    final json = await _api.multipartPost(
      endpoint,
      fields: const {},
      files: images,
      fileField: 'images',
      timeout: const Duration(seconds: 60),
    );
    return ScanResult.fromJson(json as Map<String, dynamic>);
  }

  Future<ScanResult> scanTree({
    required List<File> images,
    required Position location,
    String? notes,
    double? heightM,
    double? girthCm,
    String? healthStatus,
  }) async {
    final fields = <String, String>{
      'lat': location.latitude.toString(),
      'lng': location.longitude.toString(),
      for (final entry in locationEvidence(location).entries)
        if (entry.key != 'latitude' && entry.key != 'longitude')
          entry.key: entry.value.toString(),
    };
    if (notes != null && notes.trim().isNotEmpty) {
      fields['notes'] = notes.trim();
    }
    if (heightM != null && heightM > 0) {
      fields['height_m'] = heightM.toString();
    }
    if (girthCm != null && girthCm > 0) {
      fields['girth_cm'] = girthCm.toString();
    }
    if (healthStatus != null && healthStatus.trim().isNotEmpty) {
      fields['health_status'] = healthStatus.trim();
    }

    final json = await _api.multipartPost(
      ApiConfig.scan,
      fields: fields,
      files: images,
      fileField: 'images',
      // Multiple full-res photo uploads plus AI identification (with a
      // PlantNet -> Vertex AI fallback) routinely take longer than the
      // default 30s used for quick JSON calls.
      timeout: const Duration(seconds: 75),
    );
    return ScanResult.fromJson(json as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> reportObservation({
    required String treeId,
    required String reportedCondition,
    required Position location,
    required List<File> images,
    String? notes,
  }) async {
    final fields = <String, String>{
      'reported_condition': reportedCondition,
      'lat': location.latitude.toString(),
      'lng': location.longitude.toString(),
      'mocked': location.isMocked.toString(),
    };
    if (notes != null && notes.trim().isNotEmpty) {
      fields['notes'] = notes.trim();
    }
    final endpoint = ApiConfig.scan.replaceFirst('/scan', '/$treeId/observations');
    final json = await _api.multipartPost(
      endpoint,
      fields: fields,
      files: images,
      fileField: 'images',
      timeout: const Duration(seconds: 60),
    );
    return json as Map<String, dynamic>;
  }

  Future<ScanHistoryPage> fetchHistory({required int skip}) async {
    final json = await _api.get(
      ApiConfig.scanHistory,
      query: {'skip': '$skip', 'limit': '${ScanHistoryPage.pageSize}'},
    ) as Map<String, dynamic>;
    final data = json['data'] as List<dynamic>? ?? [];
    return ScanHistoryPage(
      items: data
          .map((e) => ScanHistoryItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      hasMore: json['has_more'] == true,
    );
  }

  /// Fetches trees within a bounding box, along with platform-wide total tree counts.
  Future<MapTreesResult> fetchMapTreesWithStats({
    double? minLat,
    double? minLng,
    double? maxLat,
    double? maxLng,
    String? userId,
    String? speciesId,
    bool mineOnly = false,
  }) async {
    final queryParams = <String, String>{};
    if (minLat != null && minLng != null && maxLat != null && maxLng != null) {
      queryParams['min_lat'] = minLat.toString();
      queryParams['min_lng'] = minLng.toString();
      queryParams['max_lat'] = maxLat.toString();
      queryParams['max_lng'] = maxLng.toString();
    }
    if (userId != null && userId.isNotEmpty) {
      queryParams['user_id'] = userId;
    }
    if (speciesId != null && speciesId.isNotEmpty) {
      queryParams['species_id'] = speciesId;
    }
    if (mineOnly) {
      queryParams['mine_only'] = 'true';
    }

    // The session (when signed in) lets the API mark the caller's own trees;
    // the map stays public and never reveals who tagged other trees.
    final json = await _api.get(
      ApiConfig.mapData,
      query: queryParams.isNotEmpty ? queryParams : null,
    );

    final raw = json as Map<String, dynamic>;
    final data = raw['data'] as List<dynamic>? ?? [];
    final totalCount = (raw['total_count'] as num?)?.toInt() ??
        (raw['count'] as num?)?.toInt() ??
        data.length;
    final userTreesCount = (raw['user_trees_count'] as num?)?.toInt() ?? 0;

    final trees = data
        .map((e) => ScanHistoryItem.fromJson(e as Map<String, dynamic>))
        .where((item) => item.hasLocation)
        .toList();

    return MapTreesResult(
      trees: trees,
      totalCount: totalCount,
      userTreesCount: userTreesCount,
    );
  }

  /// All community-tagged trees within a bounding box, for the map view.
  Future<List<ScanHistoryItem>> fetchMapTrees({
    required double minLat,
    required double minLng,
    required double maxLat,
    required double maxLng,
  }) async {
    final result = await fetchMapTreesWithStats(
      minLat: minLat,
      minLng: minLng,
      maxLat: maxLat,
      maxLng: maxLng,
    );
    return result.trees;
  }

  Future<List<PlantationSiteSummary>> fetchPlantationSites() async {
    final endpoint = ApiConfig.scan.replaceFirst('/scan', '/sites');
    final json = await _api.get(endpoint) as Map<String, dynamic>;
    final data = json['data'] as List<dynamic>? ?? [];
    return data
        .map((e) => PlantationSiteSummary.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
