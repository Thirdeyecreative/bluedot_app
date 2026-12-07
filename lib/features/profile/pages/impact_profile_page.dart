import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/api_client.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/utils/image_cache_size.dart';

final _impactProfileProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, reference) async {
      final response = await ref
          .watch(apiClientProvider)
          .get(
            '${ApiConfig.leaderboard}/profiles/${Uri.encodeComponent(reference)}',
          );
      return response as Map<String, dynamic>;
    });

class ImpactProfilePage extends ConsumerWidget {
  const ImpactProfilePage({super.key, required this.reference});

  final String reference;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(_impactProfileProvider(reference));
    return Scaffold(
      backgroundColor: AppColors.backgroundCream,
      appBar: AppBar(title: const Text('Impact profile')),
      body: profile.when(
        loading: () => const SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: AppSkeleton(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Bone(
                  height: 206,
                  borderRadius: BorderRadius.all(Radius.circular(28)),
                ),
                SizedBox(height: 18),
                Bone(
                  height: 138,
                  borderRadius: BorderRadius.all(Radius.circular(24)),
                ),
                SizedBox(height: 12),
                Bone(
                  height: 116,
                  borderRadius: BorderRadius.all(Radius.circular(20)),
                ),
              ],
            ),
          ),
        ),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(_impactProfileProvider(reference)),
            child: const Text('Could not load this profile. Retry'),
          ),
        ),
        data: (data) => _ImpactProfileContent(data: data),
      ),
    );
  }
}

class _ImpactProfileContent extends StatelessWidget {
  const _ImpactProfileContent({required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formats = MaterialLocalizations.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    String count(String key) =>
        formats.formatDecimal((data[key] as num?)?.toInt() ?? 0);

    final name = (data['name'] as String?)?.trim();
    final avatar = (data['avatar_url'] as String?)?.trim();
    final level = (data['level'] as String?)?.trim();
    final displayName = name != null && name.isNotEmpty ? name : 'Anonymous';

    final hero = _ImpactHero(
      name: displayName,
      avatar: avatar,
      level: level ?? '',
      points: count('points'),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (reduceMotion)
                  hero
                else
                  hero
                      .animate()
                      .fadeIn(duration: 240.ms)
                      .slideY(
                        begin: 0.05,
                        end: 0,
                        duration: 320.ms,
                        curve: Curves.easeOutCubic,
                      ),
                const SizedBox(height: 24),
                Text(
                  'Fieldwork',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: AppColors.textDark,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                _TreeCountCard(value: count('trees')),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    const gap = 10.0;
                    final scale =
                        MediaQuery.textScalerOf(context).scale(14) / 14;
                    final columns = constraints.maxWidth >= 320 && scale <= 1.3
                        ? 3
                        : (scale <= 1.75 ? 2 : 1);
                    final width =
                        (constraints.maxWidth - gap * (columns - 1)) / columns;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        _ImpactStat(
                          width: width,
                          icon: Icons.eco_outlined,
                          tint: const Color(0xFFEAF3E8),
                          accent: AppColors.primaryGreen,
                          label: 'Species tagged',
                          value: count('species'),
                        ),
                        _ImpactStat(
                          width: width,
                          icon: Icons.event_available_outlined,
                          tint: AppColors.softBluePill,
                          accent: AppColors.primaryBlue,
                          label: 'Drives attended',
                          value: count('drives_attended'),
                        ),
                        _ImpactStat(
                          width: width,
                          icon: Icons.workspace_premium_outlined,
                          tint: AppColors.ecoIndexBg,
                          accent: AppColors.ecoIndexText,
                          label: 'Badges earned',
                          value: count('badges'),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ImpactHero extends StatelessWidget {
  const _ImpactHero({
    required this.name,
    required this.avatar,
    required this.level,
    required this.points,
  });

  final String name;
  final String? avatar;
  final String level;
  final String points;

  @override
  Widget build(BuildContext context) {
    final styles = Theme.of(context).textTheme;
    final levelIcon = switch (level.toLowerCase()) {
      'guardian' => Icons.shield_outlined,
      'ranger' => Icons.explore_outlined,
      'sapling' => Icons.park_outlined,
      _ => Icons.spa_outlined,
    };

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.primaryBlue, Color(0xFF202F69)],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -36,
              top: -43,
              child: ExcludeSemantics(
                child: Icon(
                  Icons.eco_rounded,
                  size: 190,
                  color: Colors.white.withAlpha(23),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.primaryYellow,
                            width: 2,
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 28,
                          backgroundColor: AppColors.softBluePill,
                          foregroundImage: avatar != null && avatar!.isNotEmpty
                              ? ResizeImage(CachedNetworkImageProvider(avatar!), width: coverCacheWidth(context, 56, 56))
                              : null,
                          onForegroundImageError:
                              avatar != null && avatar!.isNotEmpty
                              ? (_, _) {}
                              : null,
                          child: Text(
                            name.characters.first.toUpperCase(),
                            style: styles.headlineSmall?.copyWith(
                              color: AppColors.primaryBlue,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: styles.headlineSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (level.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 5,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Icon(
                                    levelIcon,
                                    size: 16,
                                    color: AppColors.primaryYellow,
                                  ),
                                  Text(
                                    level,
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(24),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white.withAlpha(43)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          const _StatIcon(
                            icon: Icons.bolt_rounded,
                            tint: AppColors.primaryYellow,
                            accent: Color(0xFF402F0F),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 2,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  points,
                                  style: styles.headlineSmall?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const Text(
                                  'Impact XP',
                                  style: TextStyle(color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                        ],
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

class _TreeCountCard extends StatelessWidget {
  const _TreeCountCard({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) {
    final styles = Theme.of(context).textTheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: ColoredBox(
        color: const Color(0xFFE5F1DF),
        child: Stack(
          children: [
            Positioned(
              right: 8,
              bottom: -30,
              child: ExcludeSemantics(
                child: Icon(
                  Icons.forest_rounded,
                  size: 156,
                  color: AppColors.primaryGreen.withAlpha(38),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _StatIcon(
                    icon: Icons.park_rounded,
                    tint: AppColors.primaryGreen,
                    accent: Colors.white,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    value,
                    style: styles.headlineMedium?.copyWith(
                      color: AppColors.primaryGreen,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const Text(
                    'Trees tagged',
                    style: TextStyle(
                      color: AppColors.textDark,
                      fontWeight: FontWeight.w700,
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

class _ImpactStat extends StatelessWidget {
  const _ImpactStat({
    required this.width,
    required this.icon,
    required this.tint,
    required this.accent,
    required this.label,
    required this.value,
  });

  final double width;
  final IconData icon;
  final Color tint;
  final Color accent;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      constraints: const BoxConstraints(minHeight: 124),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StatIcon(icon: icon, tint: tint, accent: accent),
          const SizedBox(height: 8),
          Text(
            value,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: AppColors.textDark,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: AppColors.textDark, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _StatIcon extends StatelessWidget {
  const _StatIcon({
    required this.icon,
    required this.tint,
    required this.accent,
  });

  final IconData icon;
  final Color tint;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: SizedBox.square(
        dimension: 38,
        child: Icon(icon, color: accent, size: 21),
      ),
    );
  }
}
