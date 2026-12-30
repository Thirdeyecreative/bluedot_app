import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/skeletons.dart';
import '../models/scan_result_model.dart';
import 'report_tree_condition_sheet.dart';
import 'scan_shared_widgets.dart';
import '../../../core/utils/image_cache_size.dart';

/// Read-only detail view for a past scan, opened from the Profile page's
/// Recent Scans list. Shows the same identity/CO2 info as the live scan
/// result, plus whether the species is still pending admin review.
class ScanHistoryDetailSheet extends StatelessWidget {
  final ScanHistoryItem item;
  const ScanHistoryDetailSheet({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final pn = item.plantnetData;
    final species = item.species;
    final displayScientificName = species?.scientificName ?? pn?.scientificName;
    final displayCommonName = species?.localName ?? pn?.commonName;
    final co2 = species?.co2OffsetFactor;
    final gallery = <String>[
      ...item.imageUrls.where((u) => u.trim().isNotEmpty),
      if (item.imageUrl != null &&
          item.imageUrl!.trim().isNotEmpty &&
          !item.imageUrls.contains(item.imageUrl))
        item.imageUrl!,
    ];
    final extra = item.extraDetails;
    final condition = item.latestCondition ?? extra?['health_status'] as String?;

    // Sized to fit its content rather than forced open to a fixed fraction
    // of the screen -- a DraggableScrollableSheet's minChildSize would leave
    // empty space below short content, which looks unfinished.
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.backgroundCream,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 16, 24, 32 + MediaQuery.of(context).viewPadding.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: AppColors.borderMedium,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              if (gallery.length > 1)
                SizedBox(
                  height: 185,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: gallery.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (_, idx) => ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: CachedNetworkImage(
                        imageUrl: gallery[idx],
                        height: 185,
                        width: 210,
                        fit: BoxFit.cover,
                        memCacheWidth: coverCacheWidth(context, 210, 185),
                        placeholder: (_, _) => const AppSkeleton(child: Bone(height: 185, width: 210)),
                        errorWidget: (_, _, _) => const PlantPlaceholder(),
                      ),
                    ),
                  ),
                ).animate().fadeIn().slideY(begin: 0.1, end: 0)
              else if (gallery.isNotEmpty)
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: CachedNetworkImage(
                      imageUrl: gallery.first,
                      height: 180,
                      width: 220,
                      fit: BoxFit.cover,
                      memCacheWidth: coverCacheWidth(context, 220, 180),
                      placeholder: (_, _) => const AppSkeleton(child: Bone(height: 180, width: 220)),
                      errorWidget: (_, _, _) => const PlantPlaceholder(),
                    ),
                  ),
                ).animate().fadeIn().slideY(begin: 0.1, end: 0)
              else
                const Center(child: PlantPlaceholder()).animate().fadeIn(),

              const SizedBox(height: 20),

              if (displayScientificName != null || displayCommonName != null) ...[
                Center(
                  child: Column(
                    children: [
                      if (displayScientificName != null)
                        Text(
                          displayScientificName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontStyle: FontStyle.italic,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.slateBlue,
                          ),
                        ),
                      if (displayCommonName != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          displayCommonName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: AppColors.textDark),
                        ),
                      ],
                    ],
                  ),
                ).animate().fadeIn(delay: 100.ms),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    if (pn?.score != null)
                      PillTag(
                        icon: Icons.verified_rounded,
                        label: '${(pn!.score! * 100).toInt()}% Match',
                        color: AppColors.forestGreen,
                      ),
                    if (pn?.family != null)
                      PillTag(icon: Icons.category_rounded, label: pn!.family!, color: AppColors.slateBlue),
                    PillTag(
                      icon: item.status == 2 ? Icons.hourglass_top_rounded : item.status == 1 ? Icons.check_circle_rounded : Icons.cancel_rounded,
                      label: item.status == 2 ? 'Tag Pending review' : item.status == 1 ? 'Tag Approved' : 'Tag Rejected',
                      color: item.status == 2 ? AppColors.warningAmber : item.status == 1 ? AppColors.forestGreen : Colors.red,
                    ),
                  ],
                ).animate().fadeIn(delay: 150.ms),
              ],

              const SizedBox(height: 20),

              Co2Card(species: displayScientificName, co2: co2,
                  pendingReview: species?.co2EstimateStatus == 'pending_review' ||
                      (species?.isPendingReview ?? false),
                ).animate().fadeIn(delay: 200.ms),

              if (condition != null || (extra != null && extra.isNotEmpty)) ...[
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Field Details',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textDark),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          if (condition != null)
                            Text('Condition: ${condition.toUpperCase()}',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.forestGreen)),
                          if (extra?['height_m'] != null)
                            Text('Height: ${extra!['height_m']} m',
                                style: const TextStyle(fontSize: 12, color: AppColors.textMedium)),
                          if (extra?['girth_cm'] != null)
                            Text('Girth: ${extra!['girth_cm']} cm',
                                style: const TextStyle(fontSize: 12, color: AppColors.textMedium)),
                        ],
                      ),
                      if (extra?['notes'] != null && (extra!['notes'] as String).trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          extra['notes'] as String,
                          style: const TextStyle(fontSize: 12, color: AppColors.textDark),
                        ),
                      ],
                      if (pn?.estimatedTreeAgeYears != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Est. Tree Age: ~${pn!.estimatedTreeAgeYears!.round()} yrs (AI-estimated; may not be accurate)',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slateBlue),
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              if ((extra == null || extra.isEmpty) && condition == null && pn?.estimatedTreeAgeYears != null) ...[
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Text(
                    'Est. Tree Age: ~${pn!.estimatedTreeAgeYears!.round()} yrs (AI-estimated; may not be accurate)',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slateBlue),
                  ),
                ),
              ],

              const SizedBox(height: 16),

              SizedBox(
                width: double.infinity,
                height: 46,
                child: OutlinedButton.icon(
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: AppColors.backgroundCream,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                      ),
                      builder: (_) => ReportTreeConditionSheet(treeId: item.id),
                    );
                  },
                  icon: const Icon(Icons.report_problem_outlined, size: 18),
                  label: const Text('Report Condition / Damage'),
                  style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
                ),
              ),

              const SizedBox(height: 18),

              Center(
                child: Text(
                  item.taggedAt != null ? 'Tagged on ${_formatDate(item.taggedAt!)}' : 'Tagged',
                  style: const TextStyle(color: AppColors.textMedium, fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(String iso) {
    final date = DateTime.tryParse(iso);
    if (date == null) return iso;
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}
