import 'package:flutter/material.dart';
import '../../../core/constants/app_assets.dart';
import '../../../core/constants/app_colors.dart';

class _TutorialStepData {
  final String title;
  final String subtitle;
  final String badge;
  final IconData icon;
  final Color accentColor;
  final String? previewAsset;
  final String highlight;

  const _TutorialStepData({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.icon,
    required this.accentColor,
    required this.highlight,
    this.previewAsset,
  });
}

const _greenLensSteps = <_TutorialStepData>[
  _TutorialStepData(
    title: 'Capture Clear Photos',
    subtitle:
        'Take 1 to 5 photos of different parts of the same tree — full shape, leaves, trunk bark, flowers or fruits.',
    badge: 'Step 1 of 4',
    icon: Icons.photo_camera_rounded,
    accentColor: AppColors.primaryGreen,
    previewAsset: AppAssets.tutorialFullTree,
    highlight: 'Multiple clear angles give AI much stronger botanical clues.',
  ),
  _TutorialStepData(
    title: 'AI Tree Identification',
    subtitle:
        'AI analyzes your photos to suggest the species and botanical profile while you review or add field measurements.',
    badge: 'Step 2 of 4',
    icon: Icons.auto_awesome_rounded,
    accentColor: AppColors.primaryBlue,
    previewAsset: AppAssets.tutorialLeaves,
    highlight: 'You can review species info, height, girth, and condition.',
  ),
  _TutorialStepData(
    title: 'Walk Up to the Trunk',
    subtitle:
        'After identifying the tree, walk right up to its trunk so BlueDot can lock accurate GPS coordinates.',
    badge: 'Step 3 of 4',
    icon: Icons.my_location_rounded,
    accentColor: Color(0xFFB56A3C),
    previewAsset: AppAssets.tutorialTrunkBark,
    highlight: 'Trunk-side GPS keeps the Eco Garden map accurate for everyone.',
  ),
  _TutorialStepData(
    title: 'Save to Eco Garden',
    subtitle:
        'Submit your verified tree tag to grow the community Eco Garden and earn Impact Points (XP) and badges.',
    badge: 'Step 4 of 4',
    icon: Icons.park_rounded,
    accentColor: Color(0xFF3E6E6B),
    previewAsset: AppAssets.tutorialFlowersFruits,
    highlight: 'Existing tagged trees can also receive health & condition updates.',
  ),
];

/// Dedicated 4-step skippable tutorial explaining The Green Lens workflow.
/// Returns `true` when the user skips or taps "Let's Scan a Tree", and `null`
/// only when dismissed externally.
class GreenLensTutorialSheet extends StatefulWidget {
  final bool replayOnly;

  const GreenLensTutorialSheet({super.key, this.replayOnly = false});

  static Future<bool?> show(
    BuildContext context, {
    bool replayOnly = false,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => GreenLensTutorialSheet(replayOnly: replayOnly),
    );
  }

  @override
  State<GreenLensTutorialSheet> createState() => _GreenLensTutorialSheetState();
}

class _GreenLensTutorialSheetState extends State<GreenLensTutorialSheet> {
  final PageController _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int target) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _controller.jumpToPage(target);
    } else {
      _controller.animateToPage(
        target,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isFirst = _index == 0;
    final isLast = _index == _greenLensSteps.length - 1;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;

    return SafeArea(
      top: false,
      child: Container(
        constraints: BoxConstraints(maxHeight: maxHeight),
        decoration: const BoxDecoration(
          color: AppColors.backgroundCream,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderMedium,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 4),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.primaryGreen.withAlpha(24),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.camera_alt_rounded,
                          size: 14,
                          color: AppColors.primaryGreen,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'How Green Lens Works',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(
                      widget.replayOnly ? 'Close' : 'Skip',
                      style: const TextStyle(
                        color: AppColors.textMedium,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SizedBox(
                height: 390,
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _greenLensSteps.length,
                  onPageChanged: (value) => setState(() => _index = value),
                  itemBuilder: (context, idx) {
                    final step = _greenLensSteps[idx];
                    return AnimatedScale(
                      scale: idx == _index || reduceMotion ? 1.0 : 0.96,
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (step.previewAsset != null)
                              Expanded(
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(20),
                                      child: Image.asset(
                                        step.previewAsset!,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    Positioned.fill(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(20),
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Colors.transparent,
                                              Colors.black.withAlpha(115),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      top: 12,
                                      left: 12,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: step.accentColor,
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          step.badge,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      right: 12,
                                      bottom: 12,
                                      child: Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withAlpha(35),
                                              blurRadius: 10,
                                            ),
                                          ],
                                        ),
                                        child: Icon(
                                          step.icon,
                                          color: step.accentColor,
                                          size: 22,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            const SizedBox(height: 16),
                            Text(
                              step.title,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textDark,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              step.subtitle,
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: AppColors.textMedium,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: step.accentColor.withAlpha(18),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: step.accentColor.withAlpha(45),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.tips_and_updates_rounded,
                                    size: 16,
                                    color: step.accentColor,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      step.highlight,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: step.accentColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_greenLensSteps.length, (idx) {
                final selected = idx == _index;
                return AnimatedContainer(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  height: 7,
                  width: selected ? 22 : 7,
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.primaryBlue
                        : AppColors.borderMedium,
                    borderRadius: BorderRadius.circular(999),
                  ),
                );
              }),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
              child: Row(
                children: [
                  if (!isFirst)
                    OutlinedButton(
                      onPressed: () => _goTo(_index - 1),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(84, 48),
                        side: const BorderSide(color: AppColors.borderMedium),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Back',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                  if (!isFirst) const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: isLast
                            ? () => Navigator.of(context).pop(true)
                            : () => _goTo(_index + 1),
                        icon: Icon(
                          isLast
                              ? Icons.camera_alt_rounded
                              : Icons.arrow_forward_rounded,
                          size: 18,
                        ),
                        label: Text(
                          isLast
                              ? (widget.replayOnly
                                  ? 'Got It'
                                  : "Let's Scan a Tree")
                              : 'Next',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isLast
                              ? AppColors.primaryGreen
                              : AppColors.primaryBlue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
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
}
