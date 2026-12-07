import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/app_html_view.dart';
import '../../../core/widgets/skeletons.dart';
import '../models/blog_model.dart';
import '../providers/home_provider.dart';
import '../../../core/utils/image_cache_size.dart';

double _coverHeight(double pageHeight) =>
    math.min(300.0, math.max(0.0, pageHeight - 200));

class StoryFeedPage extends ConsumerWidget {
  const StoryFeedPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stories = ref.watch(blogsProvider);
    return Scaffold(
      backgroundColor: AppColors.backgroundCream,
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.go('/home')),
        title: const Text('Blogs and stories'),
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator.noSpinner(
          onRefresh: () async {
            try {
              await ref.refresh(blogsProvider.future);
            } catch (_) {
              // The feed renders the provider's error and retry action.
            }
          },
          child: stories.when(
            skipLoadingOnRefresh: false,
            loading: () => LayoutBuilder(
              builder: (_, constraints) => AppSkeleton(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Bone(height: _coverHeight(constraints.maxHeight)),
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: SkeletonTextLines(width: 220),
                    ),
                  ],
                ),
              ),
            ),
            error: (_, _) => Center(
              child: TextButton(
                onPressed: () => ref.invalidate(blogsProvider),
                child: const Text('Could not load stories. Retry'),
              ),
            ),
            data: (posts) => posts.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: Text('No stories yet')),
                      ),
                    ],
                  )
                : PageView.builder(
                    scrollDirection: Axis.vertical,
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: posts.length,
                    itemBuilder: (_, index) =>
                        _StoryPreview(post: posts[index]),
                  ),
          ),
        ),
      ),
    );
  }
}

class _StoryPreview extends StatelessWidget {
  const _StoryPreview({required this.post});

  final BlogPost post;

  String? get _htmlContent {
    for (final source in [post.bodyText, post.excerpt]) {
      if (source != null && source.trim().isNotEmpty) {
        return source;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final htmlContent = _htmlContent;
    final imageUrl = post.thumbnailUrl;
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: _coverHeight(constraints.maxHeight),
            child: imageUrl == null
                ? const _StoryCoverPlaceholder()
                : CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.cover,
                    memCacheWidth: coverCacheWidth(context, double.infinity, _coverHeight(constraints.maxHeight)),
                    placeholder: (_, _) => const AppSkeleton(child: Bone()),
                    errorWidget: (_, _, _) => const _StoryCoverPlaceholder(),
                  ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    post.title,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: _StoryHtmlBody(
                      htmlContent: htmlContent,
                      onReadMore: () {
                        final slug = post.slug.isEmpty ? post.id : post.slug;
                        context.push('/home/blog/${Uri.encodeComponent(slug)}');
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StoryHtmlBody extends StatefulWidget {
  const _StoryHtmlBody({
    required this.htmlContent,
    required this.onReadMore,
  });

  final String? htmlContent;
  final VoidCallback onReadMore;

  @override
  State<_StoryHtmlBody> createState() => _StoryHtmlBodyState();
}

class _StoryHtmlBodyState extends State<_StoryHtmlBody> {
  final ScrollController _scrollController = ScrollController();
  bool _hasMore = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkOverflow());
  }

  @override
  void didUpdateWidget(covariant _StoryHtmlBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.htmlContent != widget.htmlContent) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkOverflow());
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _checkOverflow() {
    if (!mounted || !_scrollController.hasClients) return;
    final overflows = _scrollController.position.maxScrollExtent > 2.0;
    if (overflows != _hasMore) {
      setState(() => _hasMore = overflows);
    }
  }

  @override
  Widget build(BuildContext context) {
    final baseStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: AppColors.textDark,
          height: 1.5,
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (_) {
              _checkOverflow();
              return false;
            },
            child: Stack(
              children: [
                ClipRect(
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    physics: const NeverScrollableScrollPhysics(),
                    child: AppHtmlView(
                      html: widget.htmlContent,
                      baseTextStyle: baseStyle,
                    ),
                  ),
                ),
                if (_hasMore)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 32,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              AppColors.backgroundCream.withAlpha(0),
                              AppColors.backgroundCream,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_hasMore)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: InkWell(
              onTap: widget.onReadMore,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    // Flexible so large accessibility text sizes cannot overflow.
                    Flexible(
                      child: Text(
                        '... Read More Article',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.primaryBlue,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    SizedBox(width: 6),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 18,
                      color: AppColors.primaryBlue,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _StoryCoverPlaceholder extends StatelessWidget {
  const _StoryCoverPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: AppColors.softBluePill,
      child: Center(
        child: Icon(
          Icons.auto_stories_outlined,
          color: AppColors.primaryBlue,
          size: 42,
        ),
      ),
    );
  }
}
