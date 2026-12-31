import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/tutorials/tutorial_provider.dart';
import '../../../core/tutorials/tutorial_service.dart';
import '../../auth/providers/auth_provider.dart';

class _OnboardingSlide {
  final String title;
  final String subtitle;
  final String badge;
  final IconData icon;
  final IconData secondaryIcon;
  final Color accentColor;
  final List<Color> gradient;

  const _OnboardingSlide({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.icon,
    required this.secondaryIcon,
    required this.accentColor,
    required this.gradient,
  });
}

const _slides = <_OnboardingSlide>[
  _OnboardingSlide(
    title: 'Welcome to BlueDot',
    subtitle:
        'Join a community turning everyday climate intent into real, verifiable trees and healthier urban ecosystems.',
    badge: 'Our Mission',
    icon: Icons.public_rounded,
    secondaryIcon: Icons.eco_rounded,
    accentColor: AppColors.primaryBlue,
    gradient: [Color(0xFF3B54A6), Color(0xFF283B7E)],
  ),
  _OnboardingSlide(
    title: 'The Green Lens',
    subtitle:
        'Capture clear photos of a tree, let AI identify the species and estimate CO2 impact, then lock its exact trunk location.',
    badge: 'AI Tree Scanner',
    icon: Icons.camera_alt_rounded,
    secondaryIcon: Icons.auto_awesome_rounded,
    accentColor: AppColors.primaryGreen,
    gradient: [Color(0xFF2E5A36), Color(0xFF477A50)],
  ),
  _OnboardingSlide(
    title: 'Eco Garden',
    subtitle:
        'Explore every geotagged tree around you on an interactive environmental map and track plantation sites in real time.',
    badge: 'Living Map',
    icon: Icons.map_rounded,
    secondaryIcon: Icons.park_rounded,
    accentColor: Color(0xFF3E6E6B),
    gradient: [Color(0xFF385F5C), Color(0xFF56837F)],
  ),
  _OnboardingSlide(
    title: 'Action Hub',
    subtitle:
        'Discover nearby plantation drives, RSVP or volunteer with QR check-in, and support verified environmental campaigns.',
    badge: 'Community Action',
    icon: Icons.volunteer_activism_rounded,
    secondaryIcon: Icons.event_available_rounded,
    accentColor: Color(0xFFB56A3C),
    gradient: [Color(0xFFB86B46), Color(0xFFDE977B)],
  ),
  _OnboardingSlide(
    title: 'Your Green Impact',
    subtitle:
        'Earn Impact Points (XP), unlock conservation badges, download volunteer certificates, and watch your contribution grow.',
    badge: 'Track Progress',
    icon: Icons.emoji_events_rounded,
    secondaryIcon: Icons.verified_rounded,
    accentColor: Color(0xFF9C721A),
    gradient: [Color(0xFF3B54A6), Color(0xFF2E5A36)],
  ),
];

/// Animated 5-page onboarding flow shown once to newly registered users
/// after profile completion, and replayable anytime from Help & Tutorials.
class OnboardingPage extends ConsumerStatefulWidget {
  final bool replayOnly;

  const OnboardingPage({super.key, this.replayOnly = false});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _saving = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish({required bool completed}) async {
    if (_saving) return;
    setState(() => _saving = true);

    try {
      if (!widget.replayOnly) {
        final userId = ref.read(currentUserProvider)?.id ?? '';
        final service = ref.read(tutorialServiceProvider);
        await service.markCompleted(TutorialKeys.appOnboarding, userId);
        await service.clearPendingOnboarding(userId);
        await service.markFeatureWalkthroughEligible(userId);
      }

      if (!mounted) return;
      if (widget.replayOnly) {
        Navigator.of(context).pop();
      } else {
        context.go('/home');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _goToPage(int index) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _pageController.jumpToPage(index);
    } else {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isFirst = _currentPage == 0;
    final isLast = _currentPage == _slides.length - 1;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      backgroundColor: AppColors.backgroundCream,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar with step label & Skip
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 16, 4),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.softBluePill,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${_currentPage + 1} of ${_slides.length}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _saving ? null : () => _finish(completed: false),
                    child: Text(
                      widget.replayOnly ? 'Close' : 'Skip',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMedium,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Swipeable pages
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (index) => setState(() => _currentPage = index),
                itemBuilder: (context, index) {
                  final slide = _slides[index];
                  return _OnboardingSlideView(
                    slide: slide,
                    reduceMotion: reduceMotion,
                  );
                },
              ),
            ),

            // Page indicators + Navigation buttons
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_slides.length, (i) {
                      final active = i == _currentPage;
                      return AnimatedContainer(
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 250),
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: active ? 26 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: active
                              ? AppColors.primaryBlue
                              : AppColors.borderMedium,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      if (!isFirst)
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _saving
                                ? null
                                : () => _goToPage(_currentPage - 1),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                              shape: const StadiumBorder(),
                              side: const BorderSide(color: AppColors.borderMedium),
                            ),
                            child: const Text('Back'),
                          ),
                        ),
                      if (!isFirst) const SizedBox(width: 12),
                      Expanded(
                        flex: isFirst ? 1 : 2,
                        child: FilledButton(
                          onPressed: _saving
                              ? null
                              : () {
                                  if (isLast) {
                                    _finish(completed: true);
                                  } else {
                                    _goToPage(_currentPage + 1);
                                  }
                                },
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primaryBlue,
                            minimumSize: const Size.fromHeight(50),
                            shape: const StadiumBorder(),
                          ),
                          child: Text(
                            isLast
                                ? (widget.replayOnly ? 'Done' : 'Get Started')
                                : 'Next',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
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

class _OnboardingSlideView extends StatelessWidget {
  final _OnboardingSlide slide;
  final bool reduceMotion;

  const _OnboardingSlideView({
    required this.slide,
    required this.reduceMotion,
  });

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final artHeight = (screenHeight * 0.30).clamp(180.0, 270.0);

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight - 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Premium Eco Illustration Card
              TweenAnimationBuilder<double>(
                key: ValueKey(slide.title),
                tween: Tween(begin: reduceMotion ? 1.0 : 0.92, end: 1.0),
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 420),
                curve: Curves.easeOutBack,
                builder: (context, scale, child) => Transform.scale(
                  scale: scale,
                  child: child,
                ),
                child: Container(
                  width: double.infinity,
                  height: artHeight,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: slide.gradient,
                    ),
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: slide.accentColor.withValues(alpha: 0.25),
                        blurRadius: 24,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        top: -28,
                        right: -28,
                        child: Container(
                          width: 128,
                          height: 128,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.10),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: -36,
                        left: -24,
                        child: Container(
                          width: 148,
                          height: 148,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.primaryYellow.withValues(alpha: 0.14),
                          ),
                        ),
                      ),
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 88,
                              height: 88,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.35),
                                  width: 2,
                                ),
                              ),
                              child: Icon(
                                slide.icon,
                                size: 44,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    slide.secondaryIcon,
                                    size: 16,
                                    color: AppColors.primaryYellow,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    slide.badge,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),
              Text(
                slide.title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
              ),
              const SizedBox(height: 12),
              Text(
                slide.subtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.textMedium,
                      height: 1.5,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
