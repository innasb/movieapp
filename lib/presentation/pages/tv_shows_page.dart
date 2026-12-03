import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../core/theme/app_theme.dart';
import '../../injection_container.dart';
import '../cubits/tv_shows_cubit.dart';
import '../cubits/tv_shows_state.dart';
import '../widgets/tv_show_card.dart';
import '../widgets/cinematic_backdrop.dart';
import '../widgets/error_display.dart';
import '../widgets/shimmer_loading.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/search_history_service.dart';

class TvShowsPage extends StatelessWidget {
  const TvShowsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<TvShowsCubit>()..loadTvShowsData(),
      child: const _TvShowsView(),
    );
  }
}

class _TvShowsView extends StatefulWidget {
  const _TvShowsView();

  @override
  State<_TvShowsView> createState() => _TvShowsViewState();
}

class _TvShowsViewState extends State<_TvShowsView> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final SearchHistoryService _searchHistoryService = sl<SearchHistoryService>();
  bool _showSearch = false;
  List<String> _searchHistory = [];

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadSearchHistory();
    _searchFocusNode.addListener(() {
      setState(() {});
    });
  }

  void _loadSearchHistory() {
    setState(() {
      _searchHistory = _searchHistoryService.getHistory();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 300) {
      context.read<TvShowsCubit>().loadMoreTvShows();
    }
  }

  void _toggleSearch() {
    setState(() {
      _showSearch = !_showSearch;
      if (!_showSearch) {
        _searchController.clear();
        _searchFocusNode.unfocus();
        context.read<TvShowsCubit>().clearSearch();
      } else {
        _searchFocusNode.requestFocus();
      }
    });
  }

  void _submitSearch(String query) {
    if (query.trim().isNotEmpty) {
      _searchHistoryService.addQuery(query.trim());
      _loadSearchHistory();
      context.read<TvShowsCubit>().onSearchChanged(query);
      _searchFocusNode.unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _showSearch
            ? TextField(
                controller: _searchController,
                focusNode: _searchFocusNode,
                autofocus: true,
                style: TextStyle(
                  color: Theme.of(context).textTheme.bodyLarge?.color,
                ),
                textInputAction: TextInputAction.search,
                onSubmitted: _submitSearch,
                decoration: InputDecoration(
                  hintText: 'search_tv_shows'.tr(),
                  hintStyle: TextStyle(
                    color: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.color?.withOpacity(0.5),
                  ),
                  border: InputBorder.none,
                  suffixIcon: IconButton(
                    icon: Icon(
                      Icons.close,
                      color: Theme.of(
                        context,
                      ).iconTheme.color?.withOpacity(0.7),
                    ),
                    onPressed: () {
                      _searchController.clear();
                      context.read<TvShowsCubit>().clearSearch();
                      setState(() {});
                    },
                  ),
                ),
                onChanged: (query) {
                  context.read<TvShowsCubit>().onSearchChanged(query);
                  setState(() {});
                },
              )
            : Text(
                'tv_shows'.tr().toUpperCase(),
                style: AppTheme.font(
                  color: AppTheme.accentText(context),
                  fontWeight: FontWeight.w700,
                  letterSpacing: 3.0,
                  fontSize: 20,
                ),
              ),
        actions: [
          IconButton(
            icon: Icon(
              _showSearch ? Icons.close : Icons.search,
              color: AppTheme.isDark(context)
                  ? Colors.white70
                  : AppTheme.lightOnSurface,
            ),
            onPressed: _toggleSearch,
          ),
          if (!_showSearch)
            IconButton(
              icon: Icon(
                Icons.notifications_outlined,
                color: AppTheme.isDark(context)
                    ? Colors.white70
                    : AppTheme.lightOnSurface,
              ),
              onPressed: () {
                context.push('/notifications');
              },
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: BlocBuilder<TvShowsCubit, TvShowsState>(
        builder: (context, state) {
          if (state is TvShowsLoading) {
            return const HomeShimmerLoading(showChips: true);
          } else if (state is TvShowsLoaded) {
            return RefreshIndicator(
              color: const Color(0xFFD4A843),
              onRefresh: () async {
                context.read<TvShowsCubit>().loadTvShowsData();
              },
              child: CustomScrollView(
                controller: _scrollController,
                slivers: [
                  // Empty state for search
                  if (state.isSearchMode && state.shows.isEmpty && _searchController.text.isNotEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.search_off,
                              color: Theme.of(
                                context,
                              ).iconTheme.color?.withOpacity(0.38),
                              size: 64,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'no_tv_shows_found'.tr(),
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).textTheme.bodyMedium?.color,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (_showSearch && _searchController.text.isEmpty && _searchHistory.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'recent_searches'.tr(),
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: Theme.of(context).textTheme.titleMedium?.color,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () async {
                                    await _searchHistoryService.clearHistory();
                                    _loadSearchHistory();
                                  },
                                  child: Text('clear'.tr()),
                                ),
                              ],
                            ),
                          ),
                          ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _searchHistory.length,
                            itemBuilder: (context, index) {
                              final query = _searchHistory[index];
                              return ListTile(
                                leading: const Icon(Icons.history),
                                title: Text(query),
                                trailing: IconButton(
                                  icon: const Icon(Icons.close, size: 16),
                                  onPressed: () async {
                                    await _searchHistoryService.removeQuery(query);
                                    _loadSearchHistory();
                                  },
                                ),
                                onTap: () {
                                  _searchController.text = query;
                                  _submitSearch(query);
                                },
                              );
                            },
                          ),
                        ],
                      ),
                    )
                  else if (state.isSearchMode) ...[
                    // Search Results grid
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      sliver: SliverGrid(
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              childAspectRatio: 0.55,
                              crossAxisSpacing: 16,
                              mainAxisSpacing: 16,
                            ),
                        delegate: SliverChildBuilderDelegate((context, index) {
                          final show = state.shows[index];
                          final heroTag = 'tv_search_${show.id}';
                          return TvShowCard(
                            tvShow: show,
                            heroTag: heroTag,
                            onTap: () {
                              context.push(
                                '/tv_detail/${show.id}',
                                extra: DetailHeroArgs(
                                  heroTag: heroTag,
                                  posterUrl: show.posterPath,
                                  backdropUrl: show.backdropPath,
                                  title: show.name,
                                ),
                              );
                            },
                          );
                        }, childCount: state.shows.length),
                      ),
                    ),
                  ] else ...[
                    // Category Chips
                    if (state.categories.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _buildCategoryChips(context, state),
                      ),

                    if (state.isCategoryLoading)
                      SliverToBoxAdapter(
                        child: _buildCategoryShimmer(context),
                      )
                    else if (state.selectedCategoryId == 0) ...[
                      // Default Layout (Trending, Top Rated)
                      SliverToBoxAdapter(
                        child: _buildSectionTitle(context, 'trending_now'.tr()),
                      ),
                      SliverToBoxAdapter(
                        child: _buildHorizontalList(
                          context,
                          state.trendingTvShows,
                          sectionKey: 'tv_trending',
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: _buildSectionTitle(context, 'top_rated'.tr()),
                      ),
                      SliverToBoxAdapter(
                        child: _buildHorizontalList(
                          context,
                          state.topRatedTvShows,
                          sectionKey: 'tv_top_rated',
                        ),
                      ),
                    ] else ...[
                      SliverToBoxAdapter(
                        child: _buildSectionTitle(
                          context,
                          state.categories
                              .firstWhere(
                                (c) => c.id == state.selectedCategoryId,
                                orElse: () => state.categories.first,
                              )
                              .name,
                        ),
                      ),
                      if (state.shows.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 48),
                            child: Center(
                              child: Text(
                                'no_tv_shows_found'.tr(),
                                style: const TextStyle(
                                  color: AppTheme.steel,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 16,
                          ),
                          sliver: SliverGrid(
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  childAspectRatio: 0.55,
                                  crossAxisSpacing: 16,
                                  mainAxisSpacing: 16,
                                ),
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                final show = state.shows[index];
                                final heroTag = 'tv_grid_${show.id}';
                                return TvShowCard(
                                  tvShow: show,
                                  heroTag: heroTag,
                                  onTap: () {
                                    context.push(
                                      '/tv_detail/${show.id}',
                                      extra: DetailHeroArgs(
                                        heroTag: heroTag,
                                        posterUrl: show.posterPath,
                                        backdropUrl: show.backdropPath,
                                        title: show.name,
                                      ),
                                    );
                                  },
                                );
                              },
                              childCount: state.shows.length,
                            ),
                          ),
                        ),
                    ],
                  ],

                  // Loading more indicator
                  if (state.isLoadingMore)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFFD4A843),
                          ),
                        ),
                      ),
                    ),

                  const SliverToBoxAdapter(child: SizedBox(height: 32)),
                ],
              ),
            );
          } else if (state is TvShowsError) {
            return ErrorDisplay(
              message: state.message,
              onRetry: () {
                context.read<TvShowsCubit>().loadTvShowsData();
              },
            );
          }
          return const SizedBox();
        },
      ),
    );
  }

  Widget _buildCategoryChips(BuildContext context, TvShowsLoaded state) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16.0),
      child: SizedBox(
        height: 48,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: state.categories.length,
          itemBuilder: (context, index) {
            final category = state.categories[index];
            final isSelected = state.selectedCategoryId == category.id;
            return Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: Center(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: AppTheme.accent(context)
                                  .withValues(alpha: 0.25),
                              blurRadius: 10,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () {
                        if (!isSelected) {
                          context
                              .read<TvShowsCubit>()
                              .loadTvShowsByCategory(category.id);
                        }
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppTheme.accent(context)
                              : AppTheme.surface(context),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isSelected
                                ? AppTheme.accent(context)
                                : AppTheme.border(context),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isSelected) ...[
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppTheme.onAccent(context),
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Text(
                              category.name.toUpperCase(),
                              style: AppTheme.font(
                                color: isSelected
                                    ? AppTheme.onAccent(context)
                                    : AppTheme.textSecondary(context),
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                fontSize: 12,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildCategoryShimmer(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ShimmerBox(width: 140, height: 20, borderRadius: 6),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.55,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
            ),
            itemCount: 6,
            itemBuilder: (_, _) => const ShimmerBox(borderRadius: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'CURATED SELECTION',
            style: AppTheme.font(
              color: AppTheme.isDark(context)
                  ? AppTheme.steel.withOpacity(0.6)
                  : AppTheme.lightPrimary,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.5,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                title.toUpperCase(),
                style: AppTheme.font(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary(context),
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.accent(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalList(
    BuildContext context,
    List shows, {
    required String sectionKey,
  }) {
    return SizedBox(
      height: 290,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        itemCount: shows.length,
        itemBuilder: (context, index) {
          final show = shows[index];
          final heroTag = '${sectionKey}_${show.id}';
          return Container(
            width: 140,
            margin: const EdgeInsets.only(right: 16),
            child: TvShowCard(
              tvShow: show,
              heroTag: heroTag,
              onTap: () {
                context.push(
                  '/tv_detail/${show.id}',
                  extra: DetailHeroArgs(
                    heroTag: heroTag,
                    posterUrl: show.posterPath,
                    backdropUrl: show.backdropPath,
                    title: show.name,
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
