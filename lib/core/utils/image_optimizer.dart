import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

/// Shrinks photos before upload.
///
/// Phone cameras save JPEGs at quality ~95 with EXIF metadata (including GPS
/// for gallery photos). Re-encoding at quality 82 with the shorter side capped
/// at [shortSide] px usually cuts the file by 50–80% with no visible loss, so
/// uploads finish faster on mobile data and plant identification gets the same
/// detail. EXIF is dropped (the app sends location separately) and the image is
/// rotated upright first, so orientation is never lost.
class ImageOptimizer {
  ImageOptimizer._();

  static const int shortSide = 1280;
  static const int quality = 82;

  /// Returns a compressed copy of [source] (deleting the original when
  /// [deleteSource] is true), or [source] itself if compression fails or would
  /// not make it smaller.
  static Future<File> forUpload(
    File source, {
    int shortSide = shortSide,
    int quality = quality,
    bool deleteSource = true,
  }) async {
    try {
      final dot = source.path.lastIndexOf('.');
      final stem = dot > 0 ? source.path.substring(0, dot) : source.path;
      final result = await FlutterImageCompress.compressAndGetFile(
        source.absolute.path,
        '${stem}_upload.jpg',
        minWidth: shortSide,
        minHeight: shortSide,
        quality: quality,
        keepExif: false,
        autoCorrectionAngle: true,
        format: CompressFormat.jpeg,
      );
      if (result == null) return source;
      final optimized = File(result.path);
      if (await optimized.length() >= await source.length()) {
        await optimized.delete();
        return source;
      }
      if (deleteSource) await deleteQuietly(source);
      return optimized;
    } catch (e) {
      debugPrint('ImageOptimizer: keeping original ${source.path}: $e');
      return source;
    }
  }

  /// Deletes a temp file, ignoring failures (the OS clears the cache directory).
  static Future<void> deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}
