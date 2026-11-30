import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/skeletons.dart';

class HomeLoadingView extends StatelessWidget {
  const HomeLoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundCream,
      body: Semantics(
        label: 'Loading Home',
        child: AppSkeleton(
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Column(
              children: [
                Container(
                  decoration: const BoxDecoration(
                    color: AppColors.primaryBlue,
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(24),
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: SizedBox(
                      height: kToolbarHeight,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Row(
                          children: [
                            const Bone.circle(size: 32),
                            const SizedBox(width: 8),
                            const SkeletonTextLines(width: 86),
                            const Spacer(),
                            for (final size in [22.0, 22.0, 36.0])
                              Padding(
                                padding: const EdgeInsets.only(left: 12),
                                child: Bone.circle(size: size),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const Row(
                        children: [
                          SkeletonTextLines(width: 134),
                          Spacer(),
                          Bone(
                            width: 58,
                            height: 26,
                            borderRadius: BorderRadius.all(Radius.circular(13)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      SkeletonPanel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SkeletonTextLines(width: 108),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                for (var i = 0; i < 3; i++)
                                  const SkeletonTextLines(width: 44),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Row(
                        children: [
                          Expanded(
                            child: SkeletonPanel(
                              child: SkeletonTextLines(width: 86),
                            ),
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: SkeletonPanel(
                              child: SkeletonTextLines(width: 76),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Row(
                        children: [
                          Expanded(
                            child: SkeletonPanel(
                              child: SkeletonTextLines(width: 64),
                            ),
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: SkeletonPanel(
                              child: SkeletonTextLines(width: 64),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Bone(
                        height: 172,
                        width: double.infinity,
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
