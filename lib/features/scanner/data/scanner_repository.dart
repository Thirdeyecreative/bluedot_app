import 'dart:io';
import 'package:geolocator/geolocator.dart';
import '../../../core/services/foreground_location.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/api_config.dart';
import '../../../core/services/api_client.dart';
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

  Future<ScanResult> scanTree({
    required List<File> images,
    required Position location,
  }) async {
    final json = await _api.multipartPost(
      ApiConfig.scan,
      fields: {
        'lat': location.latitude.toString(),
        'lng': location.longitude.toString(),
        for (final entry in locationEvidence(location).entries)
          if (entry.key != 'latitude' && entry.key != 'longitude')
            entry.key: entry.value.toString(),
      },
      files: images,
      fileField: 'images',
      // Multiple full-res photo uploads plus AI identification (with a
      // PlantNet -> Vertex AI fallback) routinely take longer than the
      // default 30s used for quick JSON calls.
      timeout: const Duration(seconds: 75),
    );
    return ScanResult.fromJson(json as Map<String, dynamic>);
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
}
