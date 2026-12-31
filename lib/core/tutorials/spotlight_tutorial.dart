import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Describes a single step in an interactive spotlight walkthrough.
class SpotlightStep {
  final GlobalKey targetKey;
  final IconData icon;
  final String title;
  final String description;
  final double borderRadius;
  final EdgeInsets padding;

  const SpotlightStep({
    required this.targetKey,
    required this.icon,
    required this.title,
    required this.description,
    this.borderRadius = 18,
    this.padding = const EdgeInsets.all(6),
  });
}

/// Reusable coach-mark / spotlight tutorial overlay that resolves widget
/// locations dynamically via [GlobalKey], scrolls off-screen targets into view,
/// dims the background with a rounded spotlight cutout, and positions a themed
/// tooltip without clipping or overflow.
class SpotlightTutorial {
  SpotlightTutorial._();

  static Future<bool> show(
    BuildContext context, {
    required List<SpotlightStep> steps,
    VoidCallback? onDismissed,
  }) async {
    if (steps.isEmpty) return false;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return false;

    final completer = _SpotlightSession(
      overlay: overlay,
      steps: steps,
      onDismissed: onDismissed,
    );
    return completer.run();
  }
}

class _SpotlightSession {
  final OverlayState overlay;
  final List<SpotlightStep> steps;
  final VoidCallback? onDismissed;
  OverlayEntry? _entry;
  int _index = 0;
  Rect? _targetRect;
  bool _closed = false;

  _SpotlightSession({
    required this.overlay,
    required this.steps,
    this.onDismissed,
  });

  Future<bool> run() async {
    await _resolveCurrentStep();
    if (_targetRect == null) {
      onDismissed?.call();
      return false;
    }

    _entry = OverlayEntry(builder: _buildOverlay);
    overlay.insert(_entry!);
    return true;
  }

  Future<void> _resolveCurrentStep() async {
    while (_index < steps.length) {
      final ctx = steps[_index].targetKey.currentContext;
      if (ctx != null && ctx.mounted) {
        try {
          await Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: 0.35,
          );
        } catch (_) {
          // Target is not inside a Scrollable (e.g. bottom nav bar).
        }
        await Future<void>.delayed(const Duration(milliseconds: 40));
        if (!ctx.mounted) {
          _index++;
          continue;
        }
        final renderObj = ctx.findRenderObject();
        if (renderObj is RenderBox && renderObj.hasSize) {
          final offset = renderObj.localToGlobal(Offset.zero);
          final pad = steps[_index].padding;
          _targetRect = Rect.fromLTWH(
            offset.dx - pad.left,
            offset.dy - pad.top,
            renderObj.size.width + pad.horizontal,
            renderObj.size.height + pad.vertical,
          );
          return;
        }
      }
      _index++;
    }
    _targetRect = null;
  }

  Future<void> _goTo(int nextIndex) async {
    if (_closed) return;
    if (nextIndex < 0) return;
    if (nextIndex >= steps.length) {
      _close();
      return;
    }
    _index = nextIndex;
    await _resolveCurrentStep();
    if (_targetRect == null) {
      _close();
      return;
    }
    _entry?.markNeedsBuild();
  }

  void _close() {
    if (_closed) return;
    _closed = true;
    _entry?.remove();
    _entry = null;
    onDismissed?.call();
  }

  Widget _buildOverlay(BuildContext context) {
    final step = steps[_index];
    final rect = _targetRect;
    if (rect == null) return const SizedBox.shrink();

    final media = MediaQuery.of(context);
    final size = media.size;
    final reduceMotion = media.disableAnimations;

    const cardWidthMax = 340.0;
    final cardWidth = math.min(cardWidthMax, size.width - 32);

    final spaceAbove = rect.top - media.padding.top - 16;
    final spaceBelow = size.height - rect.bottom - media.padding.bottom - 16;
    final showBelow = spaceBelow >= 210 || spaceBelow >= spaceAbove;

    final left = (rect.center.dx - cardWidth / 2)
        .clamp(16.0, math.max(16.0, size.width - cardWidth - 16))
        .toDouble();

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          // Dimmed scrim with rounded spotlight cutout
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              child: CustomPaint(
                painter: _SpotlightPainter(
                  target: rect,
                  radius: step.borderRadius,
                  scrimColor: Colors.black.withValues(alpha: 0.72),
                ),
              ),
            ),
          ),

          // Subtle pulse highlight ring around target
          Positioned.fromRect(
            rect: rect,
            child: IgnorePointer(
              child: _PulseHighlightRing(
                borderRadius: step.borderRadius,
                reduceMotion: reduceMotion,
              ),
            ),
          ),

          // Auto-positioned Tooltip Card
          Positioned(
            left: left,
            width: cardWidth,
            top: showBelow ? rect.bottom + 14 : null,
            bottom: showBelow ? null : (size.height - rect.top + 14),
            child: SafeArea(
              top: false,
              bottom: false,
              child: _TooltipCard(
                step: step,
                index: _index,
                total: steps.length,
                onBack: _index > 0 ? () => _goTo(_index - 1) : null,
                onNext: () => _goTo(_index + 1),
                onSkip: _close,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  final Rect target;
  final double radius;
  final Color scrimColor;

  const _SpotlightPainter({
    required this.target,
    required this.radius,
    required this.scrimColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    final hole = Path()
      ..addRRect(RRect.fromRectAndRadius(target, Radius.circular(radius)));
    final combined = Path.combine(PathOperation.difference, full, hole);
    canvas.drawPath(combined, Paint()..color = scrimColor);
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) =>
      oldDelegate.target != target || oldDelegate.radius != radius;
}

class _PulseHighlightRing extends StatefulWidget {
  final double borderRadius;
  final bool reduceMotion;

  const _PulseHighlightRing({
    required this.borderRadius,
    required this.reduceMotion,
  });

  @override
  State<_PulseHighlightRing> createState() => _PulseHighlightRingState();
}

class _PulseHighlightRingState extends State<_PulseHighlightRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    if (!widget.reduceMotion) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, _) {
        final t = widget.reduceMotion ? 0.5 : _controller.value;
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            border: Border.all(
              color: AppColors.primaryYellow.withValues(alpha: 0.75 + 0.25 * t),
              width: 2.5 + 1.5 * t,
            ),
          ),
        );
      },
    );
  }
}

class _TooltipCard extends StatelessWidget {
  final SpotlightStep step;
  final int index;
  final int total;
  final VoidCallback? onBack;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  const _TooltipCard({
    required this.step,
    required this.index,
    required this.total,
    required this.onBack,
    required this.onNext,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    final isLast = index == total - 1;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.softBluePill,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(step.icon, color: AppColors.primaryBlue, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  step.title,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.ecoIndexBg,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: AppColors.ecoIndexBorder),
                ),
                child: Text(
                  'Step ${index + 1} of $total',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ecoIndexText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            step.description,
            style: const TextStyle(
              fontSize: 13,
              height: 1.45,
              color: AppColors.textMedium,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              TextButton(
                onPressed: onSkip,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(0, 36),
                ),
                child: const Text(
                  'Skip',
                  style: TextStyle(color: AppColors.textMedium, fontWeight: FontWeight.w600),
                ),
              ),
              const Spacer(),
              if (onBack != null)
                OutlinedButton(
                  onPressed: onBack,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Back'),
                ),
              if (onBack != null) const SizedBox(width: 8),
              FilledButton(
                onPressed: onNext,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  shape: const StadiumBorder(),
                ),
                child: Text(isLast ? 'Finish' : 'Next'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
