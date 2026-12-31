import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_assets.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/tutorials/tutorial_provider.dart';
import '../../home/widgets/home_loading_view.dart';
import '../providers/auth_provider.dart';

class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage> {
  bool _hasError = false;
  bool _brandReady = false;
  bool _logoFailed = false;
  bool _showLoading = false;
  static const _logo = AssetImage(AppAssets.bluedotSplashLogo);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _navigate();
    });
  }

  Future<void> _navigate() async {
    setState(() {
      _hasError = false;
      _showLoading = _brandReady;
    });
    try {
      final results = await Future.wait([
        ref.read(authStateProvider.future),
        _finishSplash(),
      ]);
      final isLoggedIn = results.first as bool;
      final currentUser = ref.read(currentUserProvider);
      if (isLoggedIn && currentUser != null) {
        await ref.read(tutorialServiceProvider).preloadUserState(currentUser.id);
      }

      if (!mounted) return;
      context.go(isLoggedIn ? '/home' : '/login');
    } catch (e) {
      if (!mounted) return;
      setState(() => _hasError = true);
    }
  }

  Future<void> _finishSplash() async {
    if (!_brandReady) {
      await precacheImage(
        _logo,
        context,
        onError: (_, _) => _logoFailed = true,
      );
      if (!mounted) return;
      setState(() => _brandReady = true);
      await Future<void>.delayed(const Duration(milliseconds: 2200));
      if (mounted) setState(() => _showLoading = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showLoading && !_hasError) return const HomeLoadingView();

    return Scaffold(
      backgroundColor: AppColors.primaryBlue,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_brandReady) ...[
              if (_logoFailed)
                const Icon(Icons.eco_rounded, color: Colors.white, size: 80)
              else
                Image(
                  image: _logo,
                  width: (MediaQuery.sizeOf(context).width * 0.62).clamp(
                    200.0,
                    300.0,
                  ),
                ),
              const SizedBox(height: 12),
              const Text(
                'Bluedot',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Climate Action, Gamified.',
                style: TextStyle(color: Colors.white70, fontSize: 15),
              ),
            ],
            if (_hasError) ...[
              const SizedBox(height: 48),
              const Text(
                'Cannot connect to servers.\nPlease check your internet.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 14),
              ).animate().fadeIn(duration: 400.ms),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () {
                  ref.invalidate(authStateProvider);
                  _navigate();
                },
                icon: const Icon(
                  Icons.refresh_rounded,
                  color: AppColors.primaryBlue,
                ),
                label: const Text(
                  'Retry Connection',
                  style: TextStyle(
                    color: AppColors.primaryBlue,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.2, end: 0),
            ],
          ],
        ),
      ),
    );
  }
}
