import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/api_client.dart';
import '../../../core/tutorials/tutorial_provider.dart';
import '../../../core/tutorials/tutorial_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../data/scan_draft_store.dart';
import '../models/identification_session_model.dart';
import '../models/scan_result_model.dart';
import '../providers/scanner_provider.dart';
import '../widgets/ai_analyzing_overlay.dart';
import '../widgets/green_lens_tutorial_sheet.dart';
import '../widgets/scan_result_sheet.dart';
import 'guided_capture_page.dart';
import 'identification_progress_page.dart';
import 'tree_identify_review_page.dart';
import 'walk_to_tree_page.dart';

/// Entry point for "The Green Lens" (Phase 4 durable flow):
/// Capture -> Save Draft -> Upload once -> Vertex AI session (poll/retry) ->
/// Review species -> Walk to trunk (GPS + accuracy) -> Save from session
/// (0 extra uploads, 0 second AI calls) -> Clear Draft.
class GreenLensPage extends ConsumerStatefulWidget {
  const GreenLensPage({super.key});

  @override
  ConsumerState<GreenLensPage> createState() => _GreenLensPageState();
}

class _GreenLensPageState extends ConsumerState<GreenLensPage> {
  bool _saving = false;
  File? _backdrop;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrapFlow());
  }

  Future<void> _bootstrapFlow() async {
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
    final draftStore = ref.read(scanDraftStoreProvider);
    final savedDraft = await draftStore.loadDraft();
    if (savedDraft != null && mounted) {
      final choice = await _askDraftChoice(savedDraft);
      if (!mounted) return;
      if (choice == _DraftChoice.resume) {
        await _runWithDraft(savedDraft, resumeExisting: savedDraft.sessionId != null);
        return;
      }
      if (choice == _DraftChoice.discard) {
        if (savedDraft.sessionId != null) {
          // Best-effort server cancel; safe cleanup ignores any errors offline.
          ref.read(scannerRepositoryProvider).cancelIdentificationSession(savedDraft.sessionId!).catchError((_) {});
        }
        await draftStore.clearDraft(draft: savedDraft);
      } else {
        context.pop();
        return;
      }
    }

    await _captureAndRun(existingDraft: null);
  }

  Future<_DraftChoice?> _askDraftChoice(ScanDraft draft) {
    final count = draft.toCapturedPhotos().length;
    return showModalBottomSheet<_DraftChoice>(
      context: context,
      backgroundColor: AppColors.backgroundCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Resume Unfinished Tree Scan?',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'You have $count saved photo${count == 1 ? '' : 's'} from an earlier scan. You can continue right where you left off without recapturing.',
                style: const TextStyle(fontSize: 13, color: AppColors.textMedium, height: 1.4),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () => Navigator.of(ctx).pop(_DraftChoice.resume),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Resume Saved Draft'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  minimumSize: const Size.fromHeight(50),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(ctx).pop(_DraftChoice.discard),
                icon: const Icon(Icons.add_a_photo_outlined),
                label: const Text('Discard & Start Fresh'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _captureAndRun({ScanDraft? existingDraft}) async {
    if (!mounted) return;
    final photos = await Navigator.of(context).push<List<CapturedTreePhoto>>(
      MaterialPageRoute(
        builder: (_) => GuidedCapturePage(
          returnStructured: true,
          initialPhotos: existingDraft?.toCapturedPhotos(),
        ),
      ),
    );
    if (photos == null || photos.isEmpty) {
      if (mounted) context.pop();
      return;
    }

    final draft = await ref.read(scanDraftStoreProvider).saveDraftFromPhotos(
          photos,
          existing: existingDraft,
        );
    if (!mounted) return;
    await _runWithDraft(draft, resumeExisting: draft.sessionId != null);
  }

  Future<void> _runWithDraft(ScanDraft startDraft, {required bool resumeExisting}) async {
    var draft = startDraft;
    var resume = resumeExisting;

    while (mounted) {
      final outcome = await Navigator.of(context).push<IdentificationProgressOutcome>(
        MaterialPageRoute(
          builder: (_) => IdentificationProgressPage(
            initialDraft: draft,
            resumeExistingSession: resume,
          ),
        ),
      );
      if (!mounted || outcome == null) {
        if (mounted) context.pop();
        return;
      }

      draft = outcome.draft;

      if (outcome.type == ProgressOutcomeType.savedForLater) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Draft saved. Reopen Green Lens anytime to continue.'),
          ),
        );
        context.pop();
        return;
      }

      if (outcome.type == ProgressOutcomeType.editPhotos) {
        await _captureAndRun(existingDraft: draft);
        return;
      }

      if (outcome.type == ProgressOutcomeType.notIdentified) {
        final preview = outcome.session?.toScanResult() ??
            const ScanResult(
              status: 'not_identified',
              message: 'We couldn’t identify a tree in these photos. Try clearer shots.',
              treeId: '',
              pointsAwarded: 0,
              totalPoints: 0,
            );
        await _showResultSheet(preview);
        if (!mounted) return;
        // Let the user edit/retake photos instead of forcibly discarding their draft.
        await _captureAndRun(existingDraft: draft);
        return;
      }

      if (outcome.type == ProgressOutcomeType.identified && outcome.session != null) {
        final session = outcome.session!;
        final preview = session.toScanResult();
        if (preview == null) {
          resume = false;
          continue;
        }
        await _reviewAndSave(draft, session, preview);
        return;
      }

      context.pop();
      return;
    }
  }

  Future<void> _reviewAndSave(
    ScanDraft draft,
    IdentificationSession session,
    ScanResult preview,
  ) async {
    final captured = draft.toCapturedPhotos();
    final photoFiles = [for (final p in captured) p.file];

    final review = await Navigator.of(context).push<TreeReviewResult>(
      MaterialPageRoute(
        builder: (_) => TreeIdentifyReviewPage(photos: photoFiles, preview: preview),
      ),
    );
    if (review == null || !mounted) {
      if (mounted) context.pop();
      return;
    }

    // Persist review edits into draft before GPS step.
    final updatedDraft = draft.copyWith(
      notes: review.notes,
      heightM: review.heightM,
      girthCm: review.girthCm,
      healthStatus: review.healthStatus ?? draft.healthStatus,
      stage: 'review',
    );
    await ref.read(scanDraftStoreProvider).saveDraft(updatedDraft);

    if (!mounted) return;
    final treeLabel = preview.species?.localName ?? preview.plantnetData?.commonName ?? 'tree';
    final trunkLocation = await Navigator.of(context).push<Position>(
      MaterialPageRoute(
        builder: (_) => WalkToTreePage(photos: photoFiles, treeName: treeLabel),
      ),
    );
    if (trunkLocation == null || !mounted) {
      if (mounted) context.pop();
      return;
    }

    await _saveFromSession(updatedDraft, session.sessionId, review, trunkLocation, photoFiles);
  }

  Future<void> _saveFromSession(
    ScanDraft draft,
    String sessionId,
    TreeReviewResult review,
    Position location,
    List<File> photoFiles,
  ) async {
    setState(() {
      _saving = true;
      _backdrop = photoFiles.isNotEmpty ? photoFiles.first : null;
    });

    try {
      final result = await ref.read(scanResultProvider.notifier).scanFromSession(
            identificationId: sessionId,
            location: location,
            notes: review.notes,
            heightM: review.heightM,
            girthCm: review.girthCm,
            healthStatus: review.healthStatus,
          );
      if (!mounted) return;
      if (result != null) {
        await ref.read(scanDraftStoreProvider).clearDraft(draft: draft);
        if (result.isNewTag) {
          ref.read(authNotifierProvider.notifier).refreshProfile();
          ref.invalidate(scanHistoryProvider);
          ref.invalidate(mapTreesProvider);
        }
        await _showResultSheet(result);
        if (mounted) context.pop();
      } else {
        context.pop();
      }
    } catch (e) {
      if (!mounted) return;
      final message = e is ApiException ? e.message : 'Could not save tree. Your draft is safe.';
      setState(() => _saving = false);
      // Do NOT discard the draft or close the flow on save errors!
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: AppColors.errorRed),
      );
      if (e is ApiException && e.statusCode == 410) {
        final reset = await ref.read(scanDraftStoreProvider).resetSessionForRetry(draft);
        if (mounted) await _runWithDraft(reset, resumeExisting: false);
        return;
      }
      if (mounted) context.pop();
    } finally {
      if (mounted) setState(() => _saving = false);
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
    if (_saving) {
      return AiAnalyzingOverlay(
        backdropImage: _backdrop,
        title: 'Saving your tree',
        subtitle: 'Locking trunk GPS coordinates & awarding impact points...',
      );
    }
    return const Scaffold(backgroundColor: AppColors.backgroundCream);
  }
}

enum _DraftChoice { resume, discard }
