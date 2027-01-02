import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../models/scan_result_model.dart';

class TreeReviewResult {
  final String? notes;
  final double? heightM;
  final double? girthCm;
  final String? healthStatus;

  const TreeReviewResult({
    this.notes,
    this.heightM,
    this.girthCm,
    this.healthStatus,
  });
}

/// Step 1 of 2: Shows the AI-identified tree info (species, CO2, estimated age
/// with disclaimer) and lets the user optionally add field details before
/// walking up to the tree trunk to lock its exact GPS coordinates.
class TreeIdentifyReviewPage extends StatefulWidget {
  final List<File> photos;
  final ScanResult preview;

  const TreeIdentifyReviewPage({
    super.key,
    required this.photos,
    required this.preview,
  });

  @override
  State<TreeIdentifyReviewPage> createState() => _TreeIdentifyReviewPageState();
}

class _TreeIdentifyReviewPageState extends State<TreeIdentifyReviewPage> {
  String _healthStatus = 'healthy';
  final _notesController = TextEditingController();
  final _heightController = TextEditingController();
  final _girthController = TextEditingController();

  @override
  void dispose() {
    _notesController.dispose();
    _heightController.dispose();
    _girthController.dispose();
    super.dispose();
  }

  void _proceedToStep2() {
    Navigator.of(context).pop(
      TreeReviewResult(
        notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
        heightM: double.tryParse(_heightController.text.trim()),
        girthCm: double.tryParse(_girthController.text.trim()),
        healthStatus: _healthStatus,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sp = widget.preview.species;
    final pn = widget.preview.plantnetData;
    final commonName = sp?.localName ?? pn?.commonName ?? 'Identified Tree';
    final scientificName = sp?.scientificName ?? pn?.scientificName ?? '';
    final scorePct = pn?.score != null ? '${(pn!.score! * 100).round()}% AI match' : null;
    final co2 = sp?.co2OffsetFactor;
    final estAge = pn?.estimatedTreeAgeYears;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Step 1 of 2: Tree Info & Details'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            SizedBox(
              height: 84,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: widget.photos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) => ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.file(widget.photos[i], width: 84, height: 84, fit: BoxFit.cover),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.forestGreen.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.forestGreen.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    commonName,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  if (scientificName.isNotEmpty)
                    Text(
                      scientificName,
                      style: const TextStyle(fontStyle: FontStyle.italic, color: AppColors.slateBlue),
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    children: [
                      if (scorePct != null)
                        Chip(label: Text(scorePct), visualDensity: VisualDensity.compact),
                      if (pn?.family != null && pn!.family!.isNotEmpty)
                        Chip(label: Text(pn.family!), visualDensity: VisualDensity.compact),
                      if (co2 != null)
                        Chip(label: Text('~${co2.toStringAsFixed(1)} kg CO2/yr (est.)'), visualDensity: VisualDensity.compact),
                    ],
                  ),
                  if (estAge != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Est. Tree Age: ~${estAge.round()} yrs (AI-estimated; may not be accurate)',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textDark),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Add Tree Details (Optional)',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _healthStatus,
              decoration: const InputDecoration(
                labelText: 'Observed Tree Condition',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'healthy', child: Text('Healthy')),
                DropdownMenuItem(value: 'damaged', child: Text('Damaged')),
                DropdownMenuItem(value: 'diseased', child: Text('Diseased')),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _healthStatus = val);
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _heightController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Est. Height (m)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _girthController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Trunk Girth (cm)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Notes (landmark, condition, etc.)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _proceedToStep2,
              icon: const Icon(Icons.directions_walk_rounded),
              label: const Text('Step 2: Walk to Tree & Pin Location'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            ),
          ],
        ),
      ),
    );
  }
}
