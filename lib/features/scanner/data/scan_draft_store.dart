import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/identification_session_model.dart';

final scanDraftStoreProvider = Provider<ScanDraftStore>((ref) {
  return ScanDraftStore();
});

/// Stores unfinished Green Lens drafts durably in the app documents directory
/// (never OS temp cache) plus metadata in SharedPreferences so drafts survive
/// crashes, network interruptions, and full app restarts.
class ScanDraftStore {
  static const String _prefsKey = 'green_lens_active_draft_v1';

  static String _generateUuidV4() {
    final rnd = Random.secure();
    final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    final h = bytes.map(hex).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  Future<Directory> _draftDir(String draftId) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/green_lens_drafts/$draftId');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Copies photos into durable storage and creates/updates the active draft.
  /// Any change to the photo set invalidates previous `sessionId` and assigns
  /// a fresh `idempotencyKey`.
  Future<ScanDraft> saveDraftFromPhotos(
    List<CapturedTreePhoto> photos, {
    ScanDraft? existing,
  }) async {
    final draftId = existing?.draftId ?? _generateUuidV4();
    final dir = await _draftDir(draftId);

    final durableItems = <DraftPhotoItem>[];
    final keptPaths = <String>{};

    for (var i = 0; i < photos.length; i++) {
      final p = photos[i];
      final srcPath = p.file.path;
      final catStem = p.category?.id ?? 'photo';
      if (srcPath.startsWith(dir.path) && await p.file.exists()) {
        durableItems.add(DraftPhotoItem(
          path: srcPath,
          categoryId: p.category?.id,
          capturedAt: p.capturedAt,
          captureSource: p.captureSource,
          captureLat: p.captureLat,
          captureLng: p.captureLng,
          captureAccuracyM: p.captureAccuracyM,
          sha256: p.sha256,
        ));
        keptPaths.add(srcPath);
        continue;
      }
      final extIdx = srcPath.lastIndexOf('.');
      final ext = (extIdx > 0 && extIdx >= srcPath.length - 5)
          ? srcPath.substring(extIdx)
          : '.jpg';
      final destPath = '${dir.path}/${catStem}_${DateTime.now().millisecondsSinceEpoch}_$i$ext';
      final copied = await p.file.copy(destPath);
      durableItems.add(DraftPhotoItem(
        path: copied.path,
        categoryId: p.category?.id,
        capturedAt: p.capturedAt,
        captureSource: p.captureSource,
        captureLat: p.captureLat,
        captureLng: p.captureLng,
        captureAccuracyM: p.captureAccuracyM,
        sha256: p.sha256,
      ));
      keptPaths.add(copied.path);
    }

    // Remove abandoned local copies no longer in the edited draft.
    if (existing != null) {
      for (final old in existing.photos) {
        if (!keptPaths.contains(old.path) && old.path.startsWith(dir.path)) {
          try {
            final f = File(old.path);
            if (await f.exists()) await f.delete();
          } catch (_) {}
        }
      }
    }

    final photosChanged = existing == null || !_samePhotoSet(existing.photos, durableItems);
    final draft = ScanDraft(
      draftId: draftId,
      idempotencyKey: photosChanged ? _generateUuidV4() : existing.idempotencyKey,
      sessionId: photosChanged ? null : existing.sessionId,
      expiresAt: photosChanged ? null : existing.expiresAt,
      photos: durableItems,
      stage: photosChanged ? 'captured' : existing.stage,
      cachedResult: photosChanged ? null : existing.cachedResult,
      notes: existing?.notes,
      heightM: existing?.heightM,
      girthCm: existing?.girthCm,
      healthStatus: existing?.healthStatus ?? 'healthy',
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
    await saveDraft(draft);
    return draft;
  }

  bool _samePhotoSet(List<DraftPhotoItem> a, List<DraftPhotoItem> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].path != b[i].path || a[i].categoryId != b[i].categoryId) return false;
    }
    return true;
  }

  Future<void> saveDraft(ScanDraft draft) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(draft.toJson()));
  }

  Future<ScanDraft?> loadDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final draft = ScanDraft.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      if (draft.toCapturedPhotos().isEmpty) {
        await clearDraft();
        return null;
      }
      return draft;
    } catch (_) {
      return null;
    }
  }

  Future<ScanDraft> resetSessionForRetry(ScanDraft draft) async {
    final fresh = draft.copyWith(
      idempotencyKey: _generateUuidV4(),
      clearSession: true,
      clearCachedResult: true,
      stage: 'captured',
    );
    await saveDraft(fresh);
    return fresh;
  }

  Future<void> clearDraft({ScanDraft? draft}) async {
    final prefs = await SharedPreferences.getInstance();
    final existingRaw = prefs.getString(_prefsKey);
    String? draftId = draft?.draftId;
    if (draftId == null && existingRaw != null) {
      try {
        draftId = (jsonDecode(existingRaw) as Map<String, dynamic>)['draft_id'] as String?;
      } catch (_) {}
    }
    await prefs.remove(_prefsKey);
    if (draftId != null && draftId.isNotEmpty) {
      try {
        final docs = await getApplicationDocumentsDirectory();
        final dir = Directory('${docs.path}/green_lens_drafts/$draftId');
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
      } catch (_) {}
    }
  }
}
