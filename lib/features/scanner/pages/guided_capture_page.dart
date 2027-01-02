import 'dart:io';
import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/constants/app_assets.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/in_app_camera_page.dart';
import '../models/identification_session_model.dart';
import '../widgets/green_lens_tutorial_sheet.dart';
import '../widgets/photography_quality_guide_sheet.dart';

/// Reference categories retained for the optional Tree Photography Guide and
/// backward compatibility with previously saved drafts.
enum GuidedCaptureCategory {
  fullTree(
    id: 'full_tree',
    title: 'Full Tree',
    shortDesc: 'Trunk and full canopy in one frame',
    framingTip:
        'Stand a few steps back in daylight so the base, branching structure, and top crown fit cleanly.',
    referenceAsset: AppAssets.tutorialFullTree,
    icon: Icons.park_rounded,
  ),
  leaves(
    id: 'leaves',
    title: 'Leaves',
    shortDesc: 'Sharp close-up of leaf shape & edges',
    framingTip:
        'Hold the camera steady 15–30 cm away so individual leaflets, veins, and serrated edges are crisp.',
    referenceAsset: AppAssets.tutorialLeaves,
    icon: Icons.eco_rounded,
  ),
  trunkBark(
    id: 'trunk_bark',
    title: 'Trunk & Bark',
    shortDesc: 'Clear view of bark texture & pattern',
    framingTip:
        'Photograph the main trunk at eye level without harsh shadows so furrows, ridges, or colour stand out.',
    referenceAsset: AppAssets.tutorialTrunkBark,
    icon: Icons.forest_rounded,
  ),
  flowersFruits(
    id: 'flowers_fruits',
    title: 'Flowers or Fruits',
    shortDesc: 'Optional blooms, buds, pods, or fruits',
    framingTip:
        'If visible, capture flowers, seed pods, or fruits still attached to a branch.',
    referenceAsset: AppAssets.tutorialFlowersFruits,
    icon: Icons.local_florist_rounded,
  ),
  additionalAngle(
    id: 'additional_angle',
    title: 'Additional Angle',
    shortDesc: 'Another view of branches or canopy',
    framingTip:
        'Walk around the same tree and add a side or upward canopy angle for extra botanical context.',
    referenceAsset: AppAssets.tutorialAdditionalAngle,
    icon: Icons.cameraswitch_rounded,
  );

  final String id;
  final String title;
  final String shortDesc;
  final String framingTip;
  final String referenceAsset;
  final IconData icon;

  const GuidedCaptureCategory({
    required this.id,
    required this.title,
    required this.shortDesc,
    required this.framingTip,
    required this.referenceAsset,
    required this.icon,
  });
}

/// Simple, flexible, camera-only 1–5 photo capture screen for The Green Lens.
///
/// Users can snap any 1–5 live photos of the same tree in any order (3+
/// recommended) without mandatory per-category cards. Sample reference photos
/// and tips stay available on demand inside [PhotographyQualityGuideSheet].
/// Gallery uploads are disabled to protect inventory authenticity.
class GuidedCapturePage extends StatefulWidget {
  final Future<List<File>> Function(int maxRemaining)? onCameraBatchCapture;
  final Future<File?> Function(int index)? onCameraRetake;
  final List<CapturedTreePhoto>? initialPhotos;
  final bool returnStructured;

  const GuidedCapturePage({
    super.key,
    this.onCameraBatchCapture,
    this.onCameraRetake,
    this.initialPhotos,
    this.returnStructured = false,
  });

  @override
  State<GuidedCapturePage> createState() => _GuidedCapturePageState();
}

class _GuidedCapturePageState extends State<GuidedCapturePage> {
  static const int maxPhotos = 5;
  final List<CapturedTreePhoto> _photos = <CapturedTreePhoto>[];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final seeded = widget.initialPhotos;
    if (seeded != null) {
      for (final item in seeded) {
        if (item.file.existsSync() && _photos.length < maxPhotos) {
          _photos.add(item);
        }
      }
    }
  }

  int get _photoCount => _photos.length;
  int get _remaining => maxPhotos - _photoCount;

  _CoverageLevel get _coverage {
    if (_photoCount <= 1) {
      return const _CoverageLevel(
        label: '1 min · add 2 more?',
        helper: 'We recommend 3+ photos of different parts of the same tree.',
        color: AppColors.warningAmber,
        progress: 0.3,
      );
    }
    if (_photoCount == 2) {
      return const _CoverageLevel(
        label: 'Good',
        helper: 'Nice start — one more angle makes identification even stronger.',
        color: AppColors.primaryBlue,
        progress: 0.62,
      );
    }
    return const _CoverageLevel(
      label: 'Strong Coverage',
      helper: 'Great photo set for accurate identification.',
      color: AppColors.primaryGreen,
      progress: 1.0,
    );
  }

  Future<Position?> _tryCaptureTimeGps() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      final perm = await Geolocator.checkPermission();
      if (perm != LocationPermission.whileInUse && perm != LocationPermission.always) {
        return null;
      }
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 3),
        ),
      );
    } catch (_) {
      try {
        return await Geolocator.getLastKnownPosition();
      } catch (_) {
        return null;
      }
    }
  }

  Future<String?> _computeSha256(File file) async {
    try {
      final bytes = await file.readAsBytes();
      return crypto.sha256.convert(bytes).toString();
    } catch (_) {
      return null;
    }
  }

  Future<void> _enrichMetadataAt(File file, String capturedAt, {required bool useGps}) async {
    final hash = await _computeSha256(file);
    final pos = useGps ? await _tryCaptureTimeGps() : null;
    if (!mounted) return;
    final idx = _photos.indexWhere((p) => p.file.path == file.path);
    if (idx < 0) return;
    final existing = _photos[idx];
    setState(() {
      _photos[idx] = CapturedTreePhoto(
        file: file,
        category: existing.category,
        capturedAt: capturedAt,
        captureSource: 'in_app_camera',
        captureLat: pos != null && !pos.isMocked ? pos.latitude : existing.captureLat,
        captureLng: pos != null && !pos.isMocked ? pos.longitude : existing.captureLng,
        captureAccuracyM:
            pos != null && !pos.isMocked ? pos.accuracy : existing.captureAccuracyM,
        sha256: hash ?? existing.sha256,
      );
    });
  }

  Future<void> _capturePhotos() async {
    if (_busy || _remaining <= 0) return;
    setState(() => _busy = true);
    try {
      final List<File> newFiles;
      if (widget.onCameraBatchCapture != null) {
        newFiles = await widget.onCameraBatchCapture!(_remaining);
      } else {
        newFiles = await openInAppCamera(
          context,
          maxImages: _remaining,
          title: 'Green Lens Camera',
          instructionText:
              'Take 1–$_remaining live photos of the same tree (leaves, bark, canopy), then tap Done.',
        );
      }
      if (newFiles.isEmpty || !mounted) return;
      final capturedAt = DateTime.now().toUtc().toIso8601String();
      final added = <File>[];
      setState(() {
        for (final f in newFiles) {
          if (_photos.length >= maxPhotos) break;
          _photos.add(
            CapturedTreePhoto(
              file: f,
              capturedAt: capturedAt,
              captureSource: 'in_app_camera',
            ),
          );
          added.add(f);
        }
      });
      final useGps = widget.onCameraBatchCapture == null;
      for (final f in added) {
        _enrichMetadataAt(f, capturedAt, useGps: useGps);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _retakePhoto(int index) async {
    if (_busy || index < 0 || index >= _photos.length) return;
    setState(() => _busy = true);
    try {
      File? file;
      if (widget.onCameraRetake != null) {
        file = await widget.onCameraRetake!(index);
      } else {
        final shot = await openInAppCamera(
          context,
          maxImages: 1,
          title: 'Retake Photo ${index + 1}',
          instructionText: 'Take a clearer live photo of the same tree.',
          singleShot: true,
        );
        if (shot.isNotEmpty) file = shot.first;
      }
      if (file == null || !mounted) return;
      final capturedAt = DateTime.now().toUtc().toIso8601String();
      final prevCategory = _photos[index].category;
      setState(() {
        _photos[index] = CapturedTreePhoto(
          file: file!,
          category: prevCategory,
          capturedAt: capturedAt,
          captureSource: 'in_app_camera',
        );
      });
      _enrichMetadataAt(file, capturedAt, useGps: widget.onCameraRetake == null);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _removePhoto(int index) {
    if (index < 0 || index >= _photos.length) return;
    setState(() => _photos.removeAt(index));
  }

  void _submit() {
    if (_photos.isEmpty) return;
    if (widget.returnStructured) {
      Navigator.of(context).pop(List<CapturedTreePhoto>.from(_photos));
      return;
    }
    Navigator.of(context).pop([for (final p in _photos) p.file]);
  }

  @override
  Widget build(BuildContext context) {
    final coverage = _coverage;

    return Scaffold(
      backgroundColor: AppColors.backgroundCream,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundCream,
        foregroundColor: AppColors.textDark,
        elevation: 0,
        title: const Text(
          'The Green Lens',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(
            widget.returnStructured ? <CapturedTreePhoto>[] : <File>[],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Quality Guide',
            icon: const Icon(Icons.lightbulb_outline_rounded),
            onPressed: () => PhotographyQualityGuideSheet.show(context),
          ),
          IconButton(
            tooltip: 'Green Lens Tutorial',
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () =>
                GreenLensTutorialSheet.show(context, replayOnly: true),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              children: [
                // Compact header & authenticity note
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceCard,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '$_photoCount of $maxPhotos photos',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textDark,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _photoCount == 0
                                  ? AppColors.borderLight
                                  : coverage.color.withAlpha(24),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _photoCount == 0 ? 'Min 1 · 3+ ideal' : coverage.label,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: _photoCount == 0
                                    ? AppColors.textMedium
                                    : coverage.color,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: _photoCount == 0 ? 0.0 : coverage.progress,
                          minHeight: 6,
                          backgroundColor: AppColors.borderLight,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            _photoCount == 0
                                ? AppColors.borderMedium
                                : coverage.color,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _photoCount == 0
                            ? 'Capture 1–5 live photos of the same tree (3+ recommended: canopy, leaves, bark).'
                            : coverage.helper,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textMedium,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Icon(
                            Icons.verified_user_outlined,
                            size: 15,
                            color: AppColors.primaryBlue,
                          ),
                          const SizedBox(width: 6),
                          const Expanded(
                            child: Text(
                              'Live camera only — keeps tree records authentic.',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primaryBlue,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () =>
                                PhotographyQualityGuideSheet.show(context),
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            icon: const Icon(
                              Icons.tips_and_updates_rounded,
                              size: 15,
                            ),
                            label: const Text(
                              'Quality Guide',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Primary live camera capture button
                SizedBox(
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: (_busy || _remaining <= 0) ? null : _capturePhotos,
                    icon: const Icon(Icons.camera_alt_rounded, size: 19),
                    label: Text(
                      _remaining <= 0
                          ? 'Maximum $maxPhotos photos reached'
                          : _photoCount == 0
                              ? 'Capture Photos'
                              : 'Add Photo ($_photoCount/$maxPhotos)',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      disabledBackgroundColor: AppColors.borderLight,
                      foregroundColor: Colors.white,
                      disabledForegroundColor: AppColors.textLight,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Empty state or compact photo preview grid
                if (_photos.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 34,
                      horizontal: 20,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceCard,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: AppColors.primaryBlue.withAlpha(18),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.park_outlined,
                            color: AppColors.primaryBlue,
                            size: 28,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'No photos captured yet',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Snap any angle of the tree in any order.\nTap Quality Guide for sample photos & tips.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textMedium,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.82,
                    ),
                    itemCount: _photos.length,
                    itemBuilder: (_, idx) {
                      final item = _photos[idx];
                      final label = item.category?.title ?? 'Photo ${idx + 1}';
                      return Container(
                        decoration: BoxDecoration(
                          color: AppColors.surfaceCard,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.file(item.file, fit: BoxFit.cover),
                                  Positioned(
                                    top: 4,
                                    right: 4,
                                    child: GestureDetector(
                                      onTap: _busy
                                          ? null
                                          : () => _removePhoto(idx),
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withAlpha(160),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.close_rounded,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(6, 5, 4, 4),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textDark,
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: _busy
                                        ? null
                                        : () => _retakePhoto(idx),
                                    borderRadius: BorderRadius.circular(6),
                                    child: const Padding(
                                      padding: EdgeInsets.all(3),
                                      child: Icon(
                                        Icons.camera_alt_outlined,
                                        size: 14,
                                        color: AppColors.primaryBlue,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              decoration: BoxDecoration(
                color: AppColors.surfaceCard,
                border: const Border(
                  top: BorderSide(color: AppColors.borderLight),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(12),
                    blurRadius: 12,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
              child: SizedBox(
                height: 50,
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _photoCount > 0 ? _submit : null,
                  icon: const Icon(Icons.auto_awesome_rounded, size: 19),
                  label: Text(
                    _photoCount == 0
                        ? 'Add at least 1 photo to identify'
                        : 'Identify Tree ($_photoCount/$maxPhotos photos)',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGreen,
                    disabledBackgroundColor: AppColors.borderLight,
                    foregroundColor: Colors.white,
                    disabledForegroundColor: AppColors.textLight,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverageLevel {
  final String label;
  final String helper;
  final Color color;
  final double progress;

  const _CoverageLevel({
    required this.label,
    required this.helper,
    required this.color,
    required this.progress,
  });
}
