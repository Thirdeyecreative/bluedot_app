import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Marks a Stories route whose entrance was already rendered by the drag.
const storiesDragCompleted = 'stories-drag-completed';

class StoriesSwipeHome extends StatelessWidget {
  const StoriesSwipeHome({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      StoriesHorizontalSwipe(onSwipe: () => context.go('/home'), child: child);
}

class StoriesHorizontalSwipe extends StatefulWidget {
  const StoriesHorizontalSwipe({
    super.key,
    required this.onSwipe,
    required this.child,
    this.incomingPage,
  });

  final VoidCallback onSwipe;
  final Widget child;

  /// When supplied, slide this page over the stationary child from the right.
  /// Otherwise slide the child itself to the right, revealing the route below.
  final Widget? incomingPage;

  @override
  State<StoriesHorizontalSwipe> createState() => _StoriesHorizontalSwipeState();
}

class _StoriesHorizontalSwipeState extends State<StoriesHorizontalSwipe>
    with SingleTickerProviderStateMixin {
  final _overlay = OverlayPortalController();
  late final AnimationController _progress;
  bool _settling = false;
  double _distance = 0;

  bool get _opening => widget.incomingPage != null;
  double get _direction => _opening ? -1 : 1;

  @override
  void initState() {
    super.initState();
    _progress = AnimationController(vsync: this);
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  Future<void> _finish(bool commit, bool reduceMotion) async {
    if (_settling) return;
    _settling = true;
    try {
      if (!reduceMotion) {
        final remaining = (commit ? 1 - _progress.value : _progress.value);
        await _progress
            .animateTo(
              commit ? 1 : 0,
              duration: Duration(
                milliseconds: (260 * remaining).round().clamp(90, 240),
              ),
              curve: Curves.easeOutCubic,
            )
            .orCancel;
      }
      if (!mounted) return;

      if (commit) {
        widget.onSwipe();
        // Keep the completed frame visible until the router swaps the page in.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_opening && mounted) _reset();
        });
      } else {
        _reset();
      }
    } on TickerCanceled {
      // The route was removed by a separate navigation action.
    } finally {
      _settling = false;
    }
  }

  void _reset() {
    _progress.value = 0;
    if (_overlay.isShowing) _overlay.hide();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        _buildSwipe(context, constraints.maxWidth),
  );

  Widget _buildSwipe(BuildContext context, double width) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final gesture = GestureDetector(
      behavior: HitTestBehavior.translucent,
      dragStartBehavior: DragStartBehavior.down,
      onHorizontalDragStart: (_) {
        if (!_settling) _distance = 0;
      },
      onHorizontalDragUpdate: (details) {
        if (_settling) return;
        _distance += (details.primaryDelta ?? 0) * _direction;
        if (!reduceMotion) {
          _progress.value = (_distance / width).clamp(0.0, 1.0);
          if (_opening && _progress.value > 0 && !_overlay.isShowing) {
            _overlay.show();
          }
        }
      },
      onHorizontalDragEnd: (details) {
        final velocity = (details.primaryVelocity ?? 0) * _direction;
        final commit =
            _distance >= width * 0.32 || (_distance >= 40 && velocity >= 550);
        _finish(commit, reduceMotion);
      },
      onHorizontalDragCancel: () => _finish(false, reduceMotion),
      child: _opening
          ? widget.child
          : ClipRect(
              child: SlideTransition(
                position: _progress.drive(
                  Tween(begin: Offset.zero, end: const Offset(1, 0)),
                ),
                child: widget.child,
              ),
            ),
    );

    if (!_opening) return gesture;
    return OverlayPortal.targetsRootOverlay(
      controller: _overlay,
      overlayChildBuilder: (_) => Positioned.fill(
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: ClipRect(
              child: SlideTransition(
                position: _progress.drive(
                  Tween(begin: const Offset(1, 0), end: Offset.zero),
                ),
                child: widget.incomingPage,
              ),
            ),
          ),
        ),
      ),
      child: gesture,
    );
  }
}
