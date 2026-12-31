import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/app_assets.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/image_optimizer.dart';
import '../../../core/widgets/in_app_camera_page.dart';
import '../widgets/green_lens_tutorial_sheet.dart';
import '../widgets/photography_quality_guide_sheet.dart';

/// The five recommended angles/parts for guided multi-photo tree capture.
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

/// Guided 1–5 photo capture workspace for The Green Lens.
/// Returns a non-empty `List<File>` (max 5) when the user taps Identify Tree,
/// or an empty list when cancelled.
class GuidedCapturePage extends StatefulWidget {
  final Future<File?> Function(GuidedCaptureCategory category)? onCameraCapture;
  final Future<File?> Function(GuidedCaptureCategory category)? onGalleryPick;

  const GuidedCapturePage({
    super.key,
    this.onCameraCapture,
    this.onGalleryPick,
  });

  @override
  State<GuidedCapturePage> createState() => _GuidedCapturePageState();
}

class _GuidedCapturePageState extends State<GuidedCapturePage> {
  static const int maxPhotos = 5;
  final Map<GuidedCaptureCategory, File> _photos = <GuidedCaptureCategory, File>{};
  final Set<GuidedCaptureCategory> _expandedTips = <GuidedCaptureCategory>{};
  bool _busy = false;

  int get _photoCount => _photos.length;

  _CoverageLevel get _coverage {
    if (_photoCount <= 1) {
      return const _CoverageLevel(
        label: 'Limited',
        helper: 'Add 1–2 more angles (e.g. leaves or bark) if possible.',
        color: AppColors.warningAmber,
        progress: 0.3,
      );
    }
    if (_photoCount == 2) {
      return const _CoverageLevel(
        label: 'Moderate',
        helper: 'Good start — adding bark, canopy, or flowers helps even more.',
        color: AppColors.primaryBlue,
        progress: 0.62,
      );
    }
    return const _CoverageLevel(
      label: 'Strong Photo Coverage',
      helper: 'Great multi-part coverage of this tree.',
      color: AppColors.primaryGreen,
      progress: 1.0,
    );
  }

  Future<void> _captureForCategory(GuidedCaptureCategory category) async {
    if (_busy) return;
    if (!_photos.containsKey(category) && _photoCount >= maxPhotos) return;

    setState(() => _busy = true);
    try {
      File? file;
      if (widget.onCameraCapture != null) {
        file = await widget.onCameraCapture!(category);
      } else {
        final results = await openInAppCamera(
          context,
          maxImages: 1,
          title: 'Green Lens · ${category.title}',
          categoryLabel: category.title,
          instructionText: category.framingTip,
          referenceAssetPath: category.referenceAsset,
          singleShot: true,
        );
        if (results.isNotEmpty) file = results.first;
      }

      if (file != null && mounted) {
        setState(() {
          _photos[category] = file!;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickFromGallery(GuidedCaptureCategory category) async {
    if (_busy) return;
    if (!_photos.containsKey(category) && _photoCount >= maxPhotos) return;

    setState(() => _busy = true);
    try {
      File? file;
      if (widget.onGalleryPick != null) {
        file = await widget.onGalleryPick!(category);
      } else {
        final picked = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 1920,
          maxHeight: 1920,
          imageQuality: 90,
        );
        if (picked != null) {
          file = await ImageOptimizer.forUpload(File(picked.path));
        }
      }

      if (file != null && mounted) {
        setState(() {
          _photos[category] = file!;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _removeCategory(GuidedCaptureCategory category) {
    setState(() {
      _photos.remove(category);
    });
  }

  void _showReferencePreview(GuidedCaptureCategory category) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.surfaceCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: Image.asset(
                category.referenceAsset,
                fit: BoxFit.cover,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Sample: ${category.title}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    category.framingTip,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textMedium,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Close'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _submit() {
    if (_photoCount == 0) return;
    final ordered = <File>[
      for (final category in GuidedCaptureCategory.values)
        if (_photos.containsKey(category)) _photos[category]!,
    ];
    Navigator.of(context).pop(ordered);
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
          onPressed: () => Navigator.of(context).pop(<File>[]),
        ),
        actions: [
          IconButton(
            tooltip: 'Photo Quality Guide',
            icon: const Icon(Icons.tips_and_updates_outlined),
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
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
              children: [
                _CoverageHeaderCard(
                  count: _photoCount,
                  maxCount: maxPhotos,
                  coverage: coverage,
                  onOpenGuide: () => PhotographyQualityGuideSheet.show(context),
                ),
                const SizedBox(height: 14),
                for (final category in GuidedCaptureCategory.values) ...[
                  _CategoryCaptureCard(
                    category: category,
                    capturedFile: _photos[category],
                    tipExpanded: _expandedTips.contains(category),
                    busy: _busy,
                    onToggleTip: () {
                      setState(() {
                        if (!_expandedTips.add(category)) {
                          _expandedTips.remove(category);
                        }
                      });
                    },
                    onPreviewReference: () => _showReferencePreview(category),
                    onCapture: () => _captureForCategory(category),
                    onPickGallery: () => _pickFromGallery(category),
                    onRemove: () => _removeCategory(category),
                  ),
                  const SizedBox(height: 10),
                ],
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 50,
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
                ],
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

class _CoverageHeaderCard extends StatelessWidget {
  final int count;
  final int maxCount;
  final _CoverageLevel coverage;
  final VoidCallback onOpenGuide;

  const _CoverageHeaderCard({
    required this.count,
    required this.maxCount,
    required this.coverage,
    required this.onOpenGuide,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
                '$count of $maxCount photos added',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: count == 0
                      ? AppColors.borderLight
                      : coverage.color.withAlpha(24),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  count == 0 ? 'Minimum 1 photo' : coverage.label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: count == 0 ? AppColors.textMedium : coverage.color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: count == 0 ? 0.0 : coverage.progress,
              minHeight: 7,
              backgroundColor: AppColors.borderLight,
              valueColor: AlwaysStoppedAnimation<Color>(
                count == 0 ? AppColors.borderMedium : coverage.color,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            count == 0
                ? 'Photograph different parts of the same tree (minimum 1, up to 5 photos).'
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
                Icons.info_outline_rounded,
                size: 15,
                color: AppColors.primaryBlue,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'All photos should be of the same tree.',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryBlue,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onOpenGuide,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                icon: const Icon(Icons.tips_and_updates_rounded, size: 15),
                label: const Text(
                  'Quality Guide',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryCaptureCard extends StatelessWidget {
  final GuidedCaptureCategory category;
  final File? capturedFile;
  final bool tipExpanded;
  final bool busy;
  final VoidCallback onToggleTip;
  final VoidCallback onPreviewReference;
  final VoidCallback onCapture;
  final VoidCallback onPickGallery;
  final VoidCallback onRemove;

  const _CategoryCaptureCard({
    required this.category,
    required this.capturedFile,
    required this.tipExpanded,
    required this.busy,
    required this.onToggleTip,
    required this.onPreviewReference,
    required this.onCapture,
    required this.onPickGallery,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final hasPhoto = capturedFile != null;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: hasPhoto
              ? AppColors.primaryGreen.withAlpha(110)
              : AppColors.borderLight,
          width: hasPhoto ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: onPreviewReference,
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: hasPhoto
                          ? Image.file(
                              capturedFile!,
                              width: 76,
                              height: 60,
                              fit: BoxFit.cover,
                            )
                          : Image.asset(
                              category.referenceAsset,
                              width: 76,
                              height: 60,
                              fit: BoxFit.cover,
                            ),
                    ),
                    Positioned(
                      right: 4,
                      bottom: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: hasPhoto
                              ? AppColors.primaryGreen
                              : Colors.black.withAlpha(165),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          hasPhoto ? 'Added' : 'Sample',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          category.icon,
                          size: 16,
                          color: hasPhoto
                              ? AppColors.primaryGreen
                              : AppColors.primaryBlue,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            category.title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      category.shortDesc,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textMedium,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Framing Tip',
                onPressed: onToggleTip,
                icon: Icon(
                  tipExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.info_outline_rounded,
                  color: AppColors.textMedium,
                ),
              ),
            ],
          ),
          if (tipExpanded)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.backgroundCream,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.lightbulb_outline_rounded,
                    size: 16,
                    color: AppColors.primaryBlue,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      category.framingTip,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textDark,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : onCapture,
                  icon: Icon(
                    hasPhoto ? Icons.refresh_rounded : Icons.camera_alt_rounded,
                    size: 16,
                  ),
                  label: Text(hasPhoto ? 'Replace' : 'Camera'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryBlue,
                    side: const BorderSide(color: AppColors.borderMedium),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    minimumSize: const Size(0, 40),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (!hasPhoto)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : onPickGallery,
                    icon: const Icon(Icons.photo_library_outlined, size: 16),
                    label: const Text('Gallery'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textDark,
                      side: const BorderSide(color: AppColors.borderMedium),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      minimumSize: const Size(0, 40),
                    ),
                  ),
                )
              else
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : onRemove,
                    icon: const Icon(Icons.delete_outline_rounded, size: 16),
                    label: const Text('Remove'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.errorRed,
                      side: BorderSide(color: AppColors.errorRed.withAlpha(90)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      minimumSize: const Size(0, 40),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
