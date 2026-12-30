import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/api_client.dart';
import '../../../core/services/foreground_location.dart';
import '../../../core/widgets/in_app_camera_page.dart';
import '../providers/scanner_provider.dart';

class ReportTreeConditionSheet extends ConsumerStatefulWidget {
  final String treeId;

  const ReportTreeConditionSheet({super.key, required this.treeId});

  @override
  ConsumerState<ReportTreeConditionSheet> createState() =>
      _ReportTreeConditionSheetState();
}

class _ReportTreeConditionSheetState
    extends ConsumerState<ReportTreeConditionSheet> {
  String _condition = 'damaged';
  final _notesController = TextEditingController();
  List<File> _photos = [];
  bool _submitting = false;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _capturePhotos() async {
    final photos = await openInAppCamera(
      context,
      maxImages: 3,
      title: 'Condition Photo',
      instructionText:
          'Take 1–3 clear photos showing the tree condition or stump, then tap Done.',
    );
    if (photos.isNotEmpty && mounted) {
      setState(() => _photos = photos);
    }
  }

  Future<void> _submit() async {
    if (_photos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please capture at least one photo first.')),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final location = await captureForegroundLocation();
      final res = await ref.read(scannerRepositoryProvider).reportObservation(
            treeId: widget.treeId,
            reportedCondition: _condition,
            location: location,
            images: _photos,
            notes: _notesController.text,
          );
      if (!mounted) return;
      final status = res['status'] as String?;
      final message = (res['message'] as String?) ?? 'Report processed.';

      if (status == 'unverified') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message), backgroundColor: AppColors.warningAmber),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message), backgroundColor: AppColors.forestGreen),
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : 'Failed to submit report.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: AppColors.errorRed),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Report Tree Condition',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 6),
            const Text(
              'AI will verify your photo against the reported condition before sending it for admin review.',
              style: TextStyle(fontSize: 12, color: AppColors.textMedium),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _condition,
              decoration: const InputDecoration(
                labelText: 'Current Condition',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'damaged', child: Text('Damaged / Broken')),
                DropdownMenuItem(value: 'cut_down', child: Text('Cut Down / Missing')),
                DropdownMenuItem(value: 'diseased', child: Text('Diseased / Dying')),
                DropdownMenuItem(value: 'healthy', child: Text('Healthy')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _condition = v);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Details (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _submitting ? null : _capturePhotos,
              icon: const Icon(Icons.camera_alt_outlined),
              label: Text(
                _photos.isEmpty
                    ? 'Capture Live Photo(s)'
                    : '${_photos.length} photo(s) attached — Retake',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Verify & Submit Report'),
            ),
          ],
        ),
      ),
    );
  }
}
