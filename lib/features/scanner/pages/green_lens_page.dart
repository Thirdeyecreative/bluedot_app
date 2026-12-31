import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/tutorials/tutorial_provider.dart';
import '../../../core/tutorials/tutorial_service.dart';
import '../providers/scanner_provider.dart';
import '../models/scan_result_model.dart';
import '../widgets/scan_result_sheet.dart';
import '../widgets/ai_analyzing_overlay.dart';
import '../widgets/green_lens_tutorial_sheet.dart';
import 'guided_capture_page.dart';
import 'tree_identify_review_page.dart';
import 'walk_to_tree_page.dart';
import '../../../core/services/api_client.dart';
import '../../auth/providers/auth_provider.dart';

/// Entry point for "The Green Lens": opens the same in-app multi-photo
/// camera used by Suggest Site, then runs the AI identification flow.
class GreenLensPage extends ConsumerStatefulWidget {
  const GreenLensPage({super.key});

  @override
  ConsumerState<GreenLensPage> createState() => _GreenLensPageState();
}

class _GreenLensPageState extends ConsumerState<GreenLensPage> {
  bool _analyzing = false;
  File? _backdrop;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startCapture());
  }

  Future<void> _startCapture() async {
    final userId = ref.read(currentUserProvider)?.id ?? '';
    final tutorialService = ref.read(tutorialServiceProvider);
    final seenTutorial = await tutorialService.isCompleted(
      TutorialKeys.greenLensTutorial,
      userId,
    );

    if (!seenTutorial && mounted) {
      final coordinator = ref.read(tutorialCoordinatorProvider.notifier);
      if (coordinator.acquire(TutorialKeys.greenLensTutorial)) {
        bool? result;
        try {
          result = await GreenLensTutorialSheet.show(context);
        } finally {
          coordinator.release(TutorialKeys.greenLensTutorial);
        }
        await tutorialService.markCompleted(
          TutorialKeys.greenLensTutorial,
          userId,
        );
        if (!mounted) return;
        if (result == null) {
          context.pop();
          return;
        }
      }
    }

    if (!mounted) return;
    final photos = await Navigator.of(context).push<List<File>>(
      MaterialPageRoute(builder: (_) => const GuidedCapturePage()),
    );
    if (photos == null || photos.isEmpty) {
      if (mounted) context.pop();
      return;
    }

    // Step 1: Identify the tree immediately from photos while user is still standing back
    setState(() {
      _analyzing = true;
      _backdrop = photos.first;
    });

    ScanResult preview;
    try {
      preview = await ref.read(scanResultProvider.notifier).identify(images: photos);
    } catch (e) {
      if (!mounted) return;
      setState(() => _analyzing = false);
      final message = e is ApiException ? e.message : 'Identification failed. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: AppColors.errorRed),
      );
      context.pop();
      return;
    }

    if (!mounted) return;
    setState(() => _analyzing = false);

    if (preview.isNotIdentified) {
      await _showResultSheet(preview);
      if (mounted) context.pop();
      return;
    }

    final review = await Navigator.of(context).push<TreeReviewResult>(
      MaterialPageRoute(
        builder: (_) => TreeIdentifyReviewPage(photos: photos, preview: preview),
      ),
    );
    if (review == null || !mounted) {
      if (mounted) context.pop();
      return;
    }

    // Step 2: Walk up & touch the tree trunk to lock exact GPS, then save
    final treeLabel = preview.species?.localName ?? preview.plantnetData?.commonName ?? 'tree';
    final trunkLocation = await Navigator.of(context).push<Position>(
      MaterialPageRoute(
        builder: (_) => WalkToTreePage(photos: photos, treeName: treeLabel),
      ),
    );
    if (trunkLocation == null || !mounted) {
      if (mounted) context.pop();
      return;
    }

    await _runScan(photos, review, trunkLocation);
  }

  Future<void> _runScan(
    List<File> photos,
    TreeReviewResult review,
    Position location,
  ) async {
    setState(() {
      _analyzing = true;
      _backdrop = photos.first;
    });

    try {
      final result = await ref.read(scanResultProvider.notifier).scan(
        images: photos,
        location: location,
        notes: review.notes,
        heightM: review.heightM,
        girthCm: review.girthCm,
        healthStatus: review.healthStatus,
      );
      if (!mounted) return;
      if (result != null) {
        if (result.isNewTag) {
          ref.read(authNotifierProvider.notifier).refreshProfile();
          ref.invalidate(scanHistoryProvider);
          ref.invalidate(mapTreesProvider);
        }

        await _showResultSheet(result);
        if (mounted) context.pop();
      } else {
        if (mounted) context.pop();
      }
    } catch (e) {
      if (!mounted) return;
      final message = e is ApiException ? e.message : 'Scan failed. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: AppColors.errorRed),
      );
      context.pop();
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  Future<void> _showResultSheet(ScanResult result) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ScanResultSheet(result: result),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_analyzing) {
      return AiAnalyzingOverlay(backdropImage: _backdrop);
    }
    // While the in-app camera is open (pushed as its own route) or after it
    // closes with no photos, this page itself has nothing to render.
    return const Scaffold(backgroundColor: Colors.black);
  }
}
