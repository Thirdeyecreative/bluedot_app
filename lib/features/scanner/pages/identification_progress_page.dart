import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/api_client.dart';
import '../data/scan_draft_store.dart';
import '../data/scanner_repository.dart';
import '../models/identification_session_model.dart';

enum ProgressOutcomeType {
  identified,
  notIdentified,
  editPhotos,
  savedForLater,
  cancelled,
}

class IdentificationProgressOutcome {
  final ProgressOutcomeType type;
  final ScanDraft draft;
  final IdentificationSession? session;

  const IdentificationProgressOutcome({
    required this.type,
    required this.draft,
    this.session,
  });
}

/// Polished, truthful identification progress and error recovery screen.
/// Displays real processing stages (no fabricated percentages), confirms local
/// and cloud photo storage, and lets users Retry, Edit Photos, or Save for Later.
class IdentificationProgressPage extends ConsumerStatefulWidget {
  final ScanDraft initialDraft;
  final bool resumeExistingSession;

  const IdentificationProgressPage({
    super.key,
    required this.initialDraft,
    this.resumeExistingSession = false,
  });

  @override
  ConsumerState<IdentificationProgressPage> createState() =>
      _IdentificationProgressPageState();
}

class _IdentificationProgressPageState
    extends ConsumerState<IdentificationProgressPage> {
  late ScanDraft _draft;
  IdentificationSession? _session;
  Timer? _pollTimer;
  bool _uploading = false;
  bool _busyAction = false;
  bool _savedToCloud = false;
  String? _transientError;
  bool _errorRetryable = true;
  String _stageText = 'Preparing saved photos...';
  int _stageIndex = 0; // 0=local, 1=upload, 2=queued, 3=processing, 4=done

  @override
  void initState() {
    super.initState();
    _draft = widget.initialDraft;
    _startFlow();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _startFlow() async {
    if (widget.resumeExistingSession && _draft.sessionId != null) {
      setState(() {
        _savedToCloud = true;
        _stageIndex = 2;
        _stageText = 'Checking your identification session...';
        _transientError = null;
      });
      await _pollOnce();
      return;
    }
    await _createSession();
  }

  Future<void> _createSession() async {
    final photos = _draft.toCapturedPhotos();
    if (photos.isEmpty) {
      setState(() {
        _transientError = 'Your saved photos are no longer available. Please capture them again.';
        _errorRetryable = false;
      });
      return;
    }

    setState(() {
      _uploading = true;
      _transientError = null;
      _errorRetryable = true;
      _stageIndex = 1;
      _stageText = 'Uploading photos...';
    });

    try {
      final session = await ref.read(scannerRepositoryProvider).createIdentificationSession(
            photos: photos,
            idempotencyKey: _draft.idempotencyKey,
          );
      if (!mounted) return;
      _session = session;
      _savedToCloud = true;
      _draft = _draft.copyWith(
        sessionId: session.sessionId,
        expiresAt: session.expiresAt,
        stage: 'uploaded',
      );
      await ref.read(scanDraftStoreProvider).saveDraft(_draft);
      _applySessionState(session);
    } catch (e) {
      if (!mounted) return;
      final isRetryable = e is ApiException ? (e.retryable ?? (e.statusCode == 0 || e.statusCode >= 500 || e.statusCode == 429)) : true;
      setState(() {
        _uploading = false;
        _transientError = e is ApiException
            ? e.message
            : 'Could not upload your photos. Check your connection and try again.';
        _errorRetryable = isRetryable;
        _stageText = 'Upload paused — photos are saved on your phone';
      });
    }
  }

  Future<void> _pollOnce() async {
    final sid = _draft.sessionId;
    if (sid == null || !mounted) return;

    try {
      final session = await ref.read(scannerRepositoryProvider).getIdentificationSession(sid);
      if (!mounted) return;
      _session = session;
      _savedToCloud = true;
      _applySessionState(session);
    } catch (e) {
      if (!mounted) return;
      if (e is ApiException && e.statusCode == 404) {
        final reset = await ref.read(scanDraftStoreProvider).resetSessionForRetry(_draft);
        if (!mounted) return;
        setState(() {
          _draft = reset;
          _session = null;
          _transientError = 'Previous session was not found. Your photos are still saved — tap Retry to start a new one.';
          _errorRetryable = true;
        });
        return;
      }
      setState(() {
        _transientError = e is ApiException
            ? e.message
            : 'Connection interrupted while checking progress. Your photos are safe.';
        _errorRetryable = true;
      });
    }
  }

  void _applySessionState(IdentificationSession session) async {
    _pollTimer?.cancel();
    setState(() {
      _uploading = false;
      _session = session;
      _transientError = null;
    });

    if (session.isIdentified) {
      final updated = _draft.copyWith(
        stage: 'identified',
        cachedResult: session.result,
        expiresAt: session.expiresAt,
      );
      _draft = updated;
      await ref.read(scanDraftStoreProvider).saveDraft(updated);
      if (!mounted) return;
      Navigator.of(context).pop(IdentificationProgressOutcome(
        type: ProgressOutcomeType.identified,
        draft: updated,
        session: session,
      ));
      return;
    }

    if (session.isNotIdentified) {
      if (!mounted) return;
      Navigator.of(context).pop(IdentificationProgressOutcome(
        type: ProgressOutcomeType.notIdentified,
        draft: _draft,
        session: session,
      ));
      return;
    }

    if (session.isQueuedOrProcessing) {
      final idx = session.status == 'processing' ? 3 : 2;
      final txt = switch (session.status) {
        'retry_scheduled' => 'Temporary delay — retrying automatically (${session.attemptCount}/${session.maxAttempts})...',
        'processing' => 'Identifying tree species...',
        _ => 'Preparing to identify your tree...',
      };
      setState(() {
        _stageIndex = idx;
        _stageText = txt;
      });
      _pollTimer = Timer(const Duration(milliseconds: 1800), _pollOnce);
      return;
    }

    if (session.isExpired) {
      setState(() {
        _transientError = 'This identification session expired, but your photos are still saved on your phone.';
        _errorRetryable = true;
        _stageText = 'Session expired';
      });
      return;
    }

    if (session.isFailed) {
      setState(() {
        _transientError = _friendlyFailureMessage(session);
        _errorRetryable = session.errorRetryable;
        _stageText = session.errorRetryable
            ? 'Identification temporarily unavailable'
            : 'Could not complete identification';
      });
    }
  }

  String _friendlyFailureMessage(IdentificationSession s) {
    if (s.errorCode == 'AI_RATE_LIMITED') {
      return 'Tree identification is temporarily busy right now. Your photos are saved — please retry in a moment.';
    }
    if (s.errorCode == 'AI_TIMEOUT' || s.errorCode == 'AI_NETWORK_ERROR') {
      return 'The network timed out during identification. Your photos are safely saved — please retry.';
    }
    if (s.errorCode == 'AI_AUTH_ERROR' || s.errorCode == 'AI_MODEL_NOT_FOUND' || s.errorCode == 'AI_CONFIG_ERROR') {
      return 'Tree identification service is temporarily misconfigured. Your photos are saved safely.';
    }
    if (s.errorRetryable) {
      return 'Identification could not finish right now. Your photos are safely saved — try again or come back later.';
    }
    return s.errorMessage ?? 'Identification failed. Try editing or retaking your photos.';
  }

  Future<void> _handleRetry() async {
    if (_busyAction) return;
    setState(() => _busyAction = true);
    try {
      final session = _session;
      if (session == null || session.isExpired || _draft.sessionId == null) {
        final reset = await ref.read(scanDraftStoreProvider).resetSessionForRetry(_draft);
        _draft = reset;
        await _createSession();
      } else if (session.isFailed && session.errorRetryable) {
        final retried = await ref.read(scannerRepositoryProvider).retryIdentificationSession(session.sessionId);
        if (!mounted) return;
        _applySessionState(retried);
      } else {
        await _pollOnce();
      }
    } catch (e) {
      if (!mounted) return;
      if (e is ApiException && e.statusCode == 410) {
        final reset = await ref.read(scanDraftStoreProvider).resetSessionForRetry(_draft);
        _draft = reset;
        await _createSession();
      } else {
        setState(() {
          _transientError = e is ApiException ? e.message : 'Retry failed. Please try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _handleSaveForLater() async {
    _pollTimer?.cancel();
    await ref.read(scanDraftStoreProvider).saveDraft(_draft);
    if (!mounted) return;
    Navigator.of(context).pop(IdentificationProgressOutcome(
      type: ProgressOutcomeType.savedForLater,
      draft: _draft,
      session: _session,
    ));
  }

  Future<void> _handleEditPhotos() async {
    _pollTimer?.cancel();
    if (!mounted) return;
    Navigator.of(context).pop(IdentificationProgressOutcome(
      type: ProgressOutcomeType.editPhotos,
      draft: _draft,
      session: _session,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final photos = _draft.toCapturedPhotos();
    final hasError = _transientError != null;
    final isExpired = _session?.isExpired == true;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleSaveForLater();
      },
      child: Scaffold(
        backgroundColor: AppColors.backgroundCream,
        appBar: AppBar(
          backgroundColor: AppColors.backgroundCream,
          foregroundColor: AppColors.textDark,
          elevation: 0,
          title: const Text(
            'Identifying Tree',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          ),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Save for later',
            onPressed: _handleSaveForLater,
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              // Captured photos + categories strip
              SizedBox(
                height: 112,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: photos.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, i) {
                    final p = photos[i];
                    return SizedBox(
                      width: 88,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.file(
                                File(p.file.path),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            p.category?.title ?? 'Photo ${i + 1}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textMedium,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),

              // Storage confirmation badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.forestGreen.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.forestGreen.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _savedToCloud ? Icons.cloud_done_rounded : Icons.phone_android_rounded,
                      color: AppColors.forestGreen,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _savedToCloud
                            ? 'Photos saved on your phone and uploaded for analysis.'
                            : 'Photos saved safely on your phone as a local draft.',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Main status card (real stage, no fake percentage)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: hasError ? Colors.white : const Color(0xff101c42),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: hasError
                        ? AppColors.warningAmber.withValues(alpha: 0.5)
                        : Colors.transparent,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    if (hasError)
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: AppColors.warningAmber.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.cloud_off_rounded,
                          color: AppColors.warningAmber,
                          size: 26,
                        ),
                      )
                    else
                      const SizedBox(
                        width: 48,
                        height: 48,
                        child: CircularProgressIndicator(
                          strokeWidth: 3.5,
                          color: AppColors.primaryYellow,
                          backgroundColor: Colors.white24,
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      hasError
                          ? (isExpired ? 'Session Expired' : 'Paused — Photos Are Safe')
                          : _stageText,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: hasError ? AppColors.textDark : Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      hasError
                          ? _transientError!
                          : 'You can keep waiting or save for later — we won’t lose your photos.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: hasError ? AppColors.textMedium : Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _StageRow(label: 'Saved on device', done: true, active: false, dark: !hasError),
                    _StageRow(
                      label: 'Uploaded for analysis',
                      done: _savedToCloud,
                      active: _uploading,
                      dark: !hasError,
                    ),
                    _StageRow(
                      label: 'Preparing for analysis',
                      done: _stageIndex >= 3,
                      active: !hasError && _stageIndex == 2,
                      dark: !hasError,
                    ),
                    _StageRow(
                      label: 'Analyzing tree features',
                      done: _stageIndex >= 4,
                      active: !hasError && _stageIndex == 3,
                      dark: !hasError,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              if (hasError) ...[
                if (_errorRetryable || isExpired)
                  FilledButton.icon(
                    onPressed: _busyAction ? null : _handleRetry,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(
                      isExpired
                          ? 'Start New Identification'
                          : 'Retry Identification',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      minimumSize: const Size.fromHeight(50),
                    ),
                  ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _handleEditPhotos,
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Edit Photos'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: _handleSaveForLater,
                  icon: const Icon(Icons.bookmark_border_rounded),
                  label: const Text('Save for Later'),
                ),
              ] else ...[
                OutlinedButton.icon(
                  onPressed: _handleSaveForLater,
                  icon: const Icon(Icons.bookmark_border_rounded),
                  label: const Text('Save for Later & Close'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StageRow extends StatelessWidget {
  final String label;
  final bool done;
  final bool active;
  final bool dark;

  const _StageRow({
    required this.label,
    required this.done,
    required this.active,
    required this.dark,
  });

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : AppColors.textDark;
    final muted = dark ? Colors.white54 : AppColors.textMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          if (done)
            Icon(Icons.check_circle_rounded, size: 17, color: dark ? AppColors.primaryYellow : AppColors.forestGreen)
          else if (active)
            SizedBox(
              width: 17,
              height: 17,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: dark ? AppColors.primaryYellow : AppColors.primaryBlue,
              ),
            )
          else
            Icon(Icons.radio_button_unchecked_rounded, size: 17, color: muted),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: done || active ? FontWeight.w700 : FontWeight.w500,
              color: done || active ? fg : muted,
            ),
          ),
        ],
      ),
    );
  }
}
