import 'dart:io';
import '../pages/guided_capture_page.dart';
import 'scan_result_model.dart';

/// Pairs a captured photo file with its optional capture category and
/// best-effort capture-time authenticity metadata.
/// Note: Client metadata is advisory only — the server always computes its own
/// SHA-256 hash from uploaded bytes and never treats client fields as proof.
class CapturedTreePhoto {
  final File file;
  final GuidedCaptureCategory? category;
  final String? capturedAt;
  final String captureSource;
  final double? captureLat;
  final double? captureLng;
  final double? captureAccuracyM;
  final String? sha256;

  const CapturedTreePhoto({
    required this.file,
    this.category,
    this.capturedAt,
    this.captureSource = 'in_app_camera',
    this.captureLat,
    this.captureLng,
    this.captureAccuracyM,
    this.sha256,
  });

  Map<String, dynamic> toMetadataJson() => {
        'category': category?.id,
        'captured_at': capturedAt,
        'capture_source': captureSource,
        'capture_lat': captureLat,
        'capture_lng': captureLng,
        'capture_accuracy_m': captureAccuracyM,
        'client_sha256': sha256,
      };
}

/// Serializable representation of a persisted local draft photo.
class DraftPhotoItem {
  final String path;
  final String? categoryId;
  final String? capturedAt;
  final String captureSource;
  final double? captureLat;
  final double? captureLng;
  final double? captureAccuracyM;
  final String? sha256;

  const DraftPhotoItem({
    required this.path,
    this.categoryId,
    this.capturedAt,
    this.captureSource = 'in_app_camera',
    this.captureLat,
    this.captureLng,
    this.captureAccuracyM,
    this.sha256,
  });

  GuidedCaptureCategory? get category {
    if (categoryId == null || categoryId!.isEmpty || categoryId == 'unspecified') {
      return null;
    }
    for (final c in GuidedCaptureCategory.values) {
      if (c.id == categoryId) return c;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'path': path,
        'category_id': categoryId,
        'captured_at': capturedAt,
        'capture_source': captureSource,
        'capture_lat': captureLat,
        'capture_lng': captureLng,
        'capture_accuracy_m': captureAccuracyM,
        'client_sha256': sha256,
      };

  factory DraftPhotoItem.fromJson(Map<String, dynamic> json) => DraftPhotoItem(
        path: json['path'] as String? ?? '',
        categoryId: json['category_id'] as String?,
        capturedAt: json['captured_at'] as String?,
        captureSource: json['capture_source'] as String? ?? 'in_app_camera',
        captureLat: (json['capture_lat'] as num?)?.toDouble(),
        captureLng: (json['capture_lng'] as num?)?.toDouble(),
        captureAccuracyM: (json['capture_accuracy_m'] as num?)?.toDouble(),
        sha256: json['client_sha256'] as String?,
      );
}

/// Persistent server-side identification session returned by
/// `POST / GET /api/v1/app/tags/identification-sessions`.
class IdentificationSession {
  final String sessionId;
  final String status;
  final String provider;
  final String modelName;
  final String region;
  final List<String> imageUrls;
  final List<String> imageCategories;
  final Map<String, dynamic>? result;
  final String? speciesMatched;
  final bool isNewSpecies;
  final int attemptCount;
  final int maxAttempts;
  final String? errorCode;
  final String? errorClass;
  final String? errorMessage;
  final bool errorRetryable;
  final String? nextRetryAt;
  final String? expiresAt;
  final String? consumedTreeId;

  const IdentificationSession({
    required this.sessionId,
    required this.status,
    required this.provider,
    required this.modelName,
    required this.region,
    this.imageUrls = const [],
    this.imageCategories = const [],
    this.result,
    this.speciesMatched,
    this.isNewSpecies = false,
    this.attemptCount = 0,
    this.maxAttempts = 3,
    this.errorCode,
    this.errorClass,
    this.errorMessage,
    this.errorRetryable = false,
    this.nextRetryAt,
    this.expiresAt,
    this.consumedTreeId,
  });

  bool get isQueuedOrProcessing =>
      status == 'uploading' ||
      status == 'queued' ||
      status == 'processing' ||
      status == 'retry_scheduled';

  bool get isIdentified => status == 'identified';
  bool get isNotIdentified => status == 'not_identified';
  bool get isFailed => status == 'failed';
  bool get isExpired => status == 'expired';
  bool get isCancelled => status == 'cancelled';
  bool get isConsumed => status == 'consumed';

  ScanResult? toScanResult() {
    if (result == null) return null;
    final payload = Map<String, dynamic>.from(result!);
    payload.putIfAbsent('tree_id', () => consumedTreeId ?? '');
    payload.putIfAbsent('points_awarded', () => 0);
    payload.putIfAbsent('total_points', () => 0);
    payload.putIfAbsent(
      'asset_url',
      () => imageUrls.isNotEmpty ? imageUrls.first : null,
    );
    return ScanResult.fromJson(payload);
  }

  factory IdentificationSession.fromJson(Map<String, dynamic> json) =>
      IdentificationSession(
        sessionId: (json['session_id'] ?? json['identification_id'] ?? '') as String,
        status: json['status'] as String? ?? 'queued',
        provider: json['provider'] as String? ?? 'vertex_ai',
        modelName: json['model_name'] as String? ?? '',
        region: json['region'] as String? ?? '',
        imageUrls: (json['image_urls'] as List<dynamic>?)?.cast<String>() ?? const [],
        imageCategories:
            (json['image_categories'] as List<dynamic>?)?.cast<String>() ?? const [],
        result: json['result'] as Map<String, dynamic>?,
        speciesMatched: json['species_matched'] as String?,
        isNewSpecies: json['is_new_species'] as bool? ?? false,
        attemptCount: (json['attempt_count'] as num?)?.toInt() ?? 0,
        maxAttempts: (json['max_attempts'] as num?)?.toInt() ?? 3,
        errorCode: json['error_code'] as String?,
        errorClass: json['error_class'] as String?,
        errorMessage: json['error_message'] as String?,
        errorRetryable: json['error_retryable'] as bool? ?? false,
        nextRetryAt: json['next_retry_at'] as String?,
        expiresAt: json['expires_at'] as String?,
        consumedTreeId: json['consumed_tree_id'] as String?,
      );
}

/// Durable local draft persisted across app restarts and network drops.
class ScanDraft {
  final String draftId;
  final String idempotencyKey;
  final String? sessionId;
  final String? expiresAt;
  final List<DraftPhotoItem> photos;
  final String stage; // 'captured' | 'uploaded' | 'identified' | 'review'
  final Map<String, dynamic>? cachedResult;
  final String? notes;
  final double? heightM;
  final double? girthCm;
  final String healthStatus;
  final String updatedAt;

  const ScanDraft({
    required this.draftId,
    required this.idempotencyKey,
    this.sessionId,
    this.expiresAt,
    required this.photos,
    this.stage = 'captured',
    this.cachedResult,
    this.notes,
    this.heightM,
    this.girthCm,
    this.healthStatus = 'healthy',
    required this.updatedAt,
  });

  List<CapturedTreePhoto> toCapturedPhotos() => [
        for (final p in photos)
          if (p.path.isNotEmpty && File(p.path).existsSync())
            CapturedTreePhoto(
              file: File(p.path),
              category: p.category,
              capturedAt: p.capturedAt,
              captureSource: p.captureSource,
              captureLat: p.captureLat,
              captureLng: p.captureLng,
              captureAccuracyM: p.captureAccuracyM,
              sha256: p.sha256,
            ),
      ];

  ScanDraft copyWith({
    String? idempotencyKey,
    String? sessionId,
    bool clearSession = false,
    String? expiresAt,
    List<DraftPhotoItem>? photos,
    String? stage,
    Map<String, dynamic>? cachedResult,
    bool clearCachedResult = false,
    String? notes,
    double? heightM,
    double? girthCm,
    String? healthStatus,
    String? updatedAt,
  }) =>
      ScanDraft(
        draftId: draftId,
        idempotencyKey: idempotencyKey ?? this.idempotencyKey,
        sessionId: clearSession ? null : (sessionId ?? this.sessionId),
        expiresAt: clearSession ? null : (expiresAt ?? this.expiresAt),
        photos: photos ?? this.photos,
        stage: stage ?? this.stage,
        cachedResult: clearCachedResult ? null : (cachedResult ?? this.cachedResult),
        notes: notes ?? this.notes,
        heightM: heightM ?? this.heightM,
        girthCm: girthCm ?? this.girthCm,
        healthStatus: healthStatus ?? this.healthStatus,
        updatedAt: updatedAt ?? DateTime.now().toUtc().toIso8601String(),
      );

  Map<String, dynamic> toJson() => {
        'draft_id': draftId,
        'idempotency_key': idempotencyKey,
        'session_id': sessionId,
        'expires_at': expiresAt,
        'photos': photos.map((p) => p.toJson()).toList(),
        'stage': stage,
        'cached_result': cachedResult,
        'notes': notes,
        'height_m': heightM,
        'girth_cm': girthCm,
        'health_status': healthStatus,
        'updated_at': updatedAt,
      };

  factory ScanDraft.fromJson(Map<String, dynamic> json) => ScanDraft(
        draftId: json['draft_id'] as String? ?? '',
        idempotencyKey: json['idempotency_key'] as String? ?? '',
        sessionId: json['session_id'] as String?,
        expiresAt: json['expires_at'] as String?,
        photos: (json['photos'] as List<dynamic>?)
                ?.map((e) => DraftPhotoItem.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
        stage: json['stage'] as String? ?? 'captured',
        cachedResult: json['cached_result'] as Map<String, dynamic>?,
        notes: json['notes'] as String?,
        heightM: (json['height_m'] as num?)?.toDouble(),
        girthCm: (json['girth_cm'] as num?)?.toDouble(),
        healthStatus: json['health_status'] as String? ?? 'healthy',
        updatedAt: json['updated_at'] as String? ?? '',
      );
}
