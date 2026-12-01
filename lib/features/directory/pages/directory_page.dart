import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/skeletons.dart';
import '../models/species_model.dart';
import '../providers/directory_provider.dart';

class DirectoryPage extends ConsumerStatefulWidget {
  const DirectoryPage({super.key});

  @override
  ConsumerState<DirectoryPage> createState() => _DirectoryPageState();
}

class _DirectoryPageState extends ConsumerState<DirectoryPage> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    // Lookahead of 600px so next page preloads seamlessly before reaching the bottom
    if (_scrollController.hasClients &&
        _scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 600) {
      ref.read(speciesListProvider.notifier).loadMore();
    }
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    // 300ms debounce feels immediate and snappy
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        ref.read(searchQueryProvider.notifier).update(query);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final speciesAsync = ref.watch(speciesListProvider);
    final isFetchingMore = ref.watch(isFetchingMoreProvider);
    final searchQuery = ref.watch(searchQueryProvider).trim();
    final list = speciesAsync.value;
    final isInitialLoading = speciesAsync.isLoading;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        context.go('/home');
      },
      child: Scaffold(
        body: RefreshIndicator.noSpinner(
          onRefresh: () async {
            try {
              await ref.refresh(speciesListProvider.future);
            } catch (_) {
              // The directory renders the resulting provider state.
            }
          },
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              SliverAppBar(
                floating: true,
                snap: true,
                leadingWidth: 64,
                leading: Padding(
                  padding: const EdgeInsets.only(left: 16.0, top: 8.0, bottom: 8.0),
                  child: GestureDetector(
                    onTap: () => context.go('/home'),
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.primaryYellow,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: Colors.black.withAlpha(20), blurRadius: 8)],
                      ),
                      child: const Icon(Icons.arrow_back_rounded, color: AppColors.textDark, size: 20),
                    ),
                  ),
                ),
                title: Text(
                  'Botanical Directory',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(58),
                  child: Column(
                    children: [
                      // Search Bar
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                        child: TextField(
                          controller: _searchController,
                          onChanged: _onSearchChanged,
                          decoration: InputDecoration(
                            hintText: 'Search 1,500+ Indian plants (e.g. Neem, Peepal, Arjun...)',
                            prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textLight),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.close_rounded, size: 18),
                                    onPressed: () {
                                      _searchController.clear();
                                      ref.read(searchQueryProvider.notifier).update('');
                                    },
                                  )
                                : null,
                            contentPadding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                        ),
                      ),

                      const SizedBox(height: 2),
                    ],
                  ),
                ),
              ),

              if (searchQuery.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: OutlinedButton(
                      onPressed: () => context.push('/recent-scans'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryBlue,
                        side: const BorderSide(color: AppColors.primaryBlue),
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.history),
                          SizedBox(width: 12),
                          Expanded(child: Text('Your recent scans')),
                          Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                  ),
                ),

              // Active search results info banner
              if (searchQuery.isNotEmpty && list != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Row(
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlue.withAlpha(20),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${list.length} species found for "$searchQuery"',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primaryBlue,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () {
                            _searchController.clear();
                            ref.read(searchQueryProvider.notifier).update('');
                          },
                          child: const Text('Clear', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  ),
                ),

              // Main Species Content Grid
              if (isInitialLoading)
                const _SpeciesGridSkeleton(count: 8)
              else if (speciesAsync.hasError && list == null)
                SliverFillRemaining(
                  child: Center(
                    child: TextButton(
                      onPressed: () => ref.invalidate(speciesListProvider),
                      child: const Text('Could not load species. Retry'),
                    ),
                  ),
                )
              else if (list == null || list.isEmpty)
                SliverFillRemaining(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.search_off_rounded, size: 56, color: AppColors.sageGreen),
                      const SizedBox(height: 16),
                      Text(
                        searchQuery.isNotEmpty
                            ? 'No species found matching "$searchQuery"'
                            : 'No species found',
                        style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textMedium),
                      ),
                    ],
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  sliver: SliverGrid(
                    gridDelegate: _speciesGridDelegate,
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => _SpeciesCard(
                        species: list[i],
                        animateEntrance: i < 8,
                        index: i,
                      ),
                      childCount: list.length,
                      addAutomaticKeepAlives: true,
                      addRepaintBoundaries: true,
                    ),
                  ),
                ),

              // Bottom Loader for infinite pagination
              if (isFetchingMore)
                const _SpeciesGridSkeleton(count: 2),
              const SliverToBoxAdapter(child: SizedBox(height: 120)),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Species Card Widget ─────────────────────────────────────────────────────

const _speciesGridDelegate = SliverGridDelegateWithMaxCrossAxisExtent(
  maxCrossAxisExtent: 220,
  mainAxisSpacing: 12,
  crossAxisSpacing: 12,
  childAspectRatio: 0.78,
);

class _SpeciesGridSkeleton extends StatelessWidget {
  const _SpeciesGridSkeleton({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      sliver: SliverGrid.builder(
        gridDelegate: _speciesGridDelegate,
        itemCount: count,
        itemBuilder: (_, _) => AppSkeleton(
          child: SkeletonPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Bone(
                    width: double.infinity,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                const SizedBox(height: 10),
                const SkeletonTextLines(width: 110),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SpeciesCard extends StatelessWidget {
  final TreeSpecies species;
  final bool animateEntrance;
  final int index;

  const _SpeciesCard({
    required this.species,
    this.animateEntrance = false,
    this.index = 0,
  });

  @override
  Widget build(BuildContext context) {
    final card = GestureDetector(
      onTap: () => context.push('/directory/species/${species.id}'),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Genuine Botanical Image
            Expanded(
              flex: 3,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
                child: species.thumbnailUrl != null
                    ? CachedNetworkImage(
                        imageUrl: species.thumbnailUrl!,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        memCacheWidth: 350,
                        maxWidthDiskCache: 500,
                        fadeInDuration: const Duration(milliseconds: 150),
                        fadeOutDuration: const Duration(milliseconds: 80),
                        placeholder: (_, _) => Container(color: AppColors.primaryBlue.withAlpha(10)),
                        errorWidget: (_, _, _) => _PlaceholderImage(),
                      )
                    : _PlaceholderImage(),
              ),
            ),
            // Info
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      species.localName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      species.scientificName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 11, color: AppColors.textMedium),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        const Icon(Icons.cloud_done_rounded, size: 12, color: AppColors.forestGreen),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${species.co2OffsetFactor.toStringAsFixed(1)} kg CO₂/yr',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10, color: AppColors.forestGreen, fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (animateEntrance) {
      return card
          .animate()
          .fadeIn(duration: 200.ms, delay: (20 * index).ms)
          .scaleXY(begin: 0.98, end: 1.0, duration: 200.ms, delay: (20 * index).ms);
    }
    return card;
  }
}

class _PlaceholderImage extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        color: AppColors.primaryBlue.withAlpha(15),
        child: const Center(child: Icon(Icons.eco_rounded, color: AppColors.primaryBlue, size: 40)),
      );
}

