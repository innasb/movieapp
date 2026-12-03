import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../injection_container.dart';
import '../../core/theme/app_theme.dart';
import '../cubits/home_cubit.dart';
import '../cubits/home_state.dart';
import '../widgets/movie_card.dart';
import '../widgets/cinematic_backdrop.dart';
import '../widgets/error_display.dart';
import '../widgets/shimmer_loading.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/search_history_service.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<HomeCubit>()..loadHomeData(),
      child: const _HomeView(),
    );
  }
}

class _HomeView extends StatefulWidget {
  const _HomeView();

  @override
  State<_HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<_HomeView> {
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
      context.read<HomeCubit>().loadMoreMovies();
    }
  }

  void _toggleSearch() {
    setState(() {
      _showSearch = !_showSearch;
      if (!_showSearch) {
        _searchController.clear();
        _searchFocusNode.unfocus();
        context.read<HomeCubit>().clearSearch();
      } else {
        _searchFocusNode.requestFocus();
      }
    });
  }

  void _submitSearch(String query) {
    if (query.trim().isNotEmpty) {
      _searchHistoryService.addQuery(query.trim());
      _loadSearchHistory();
      context.read<HomeCubit>().onSearchChanged(query);
      _searchFocusNode.unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _showSearch
            ? _buildSearchField(context)
            : Text(
                'WATCHY',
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
              onPressed: () => context.push('/notifications'),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: BlocBuilder<HomeCubit, HomeState>(
        builder: (context, state) {
          if (state is HomeLoading) {
            return const HomeShimmerLoading();
          } else if (state is HomeLoaded) {
            return RefreshIndicator(
              color: AppTheme.gold,
              onRefresh: () async {
                context.read<HomeCubit>().loadHomeData();
              },
              child: CustomScrollView(
                controller: _scrollController,
                slivers: [
                  // ── Search Mode ──
                  if (state.isSearchMode && state.movies.isEmpty && _searchController.text.isNotEmpty)
                    _buildEmptySearch(context)
                  else if (_showSearch && _searchController.text.isEmpty && _searchHistory.isNotEmpty)
                    _buildSearchHistory(context)
                  else if (state.isSearchMode) ...[
                    _buildSearchResultsGrid(context, state),
                  ] else ...[
                    // ── Hero Banner ──
                    if (state.trendingMovies.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _buildHeroBanner(context, state),
                      ),

                    // ── Category Chips (always visible & still, unaffected by shimmer) ──
                    SliverToBoxAdapter(
                      child: Padding(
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
                                                    .withOpacity(0.25),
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
                                                .read<HomeCubit>()
                                                .loadMoviesByCategory(category.id);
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
                      ),
                    ),

                    // ── Content Section ──
                    if (state.isCategoryLoading)
                      SliverToBoxAdapter(
                        child: _buildCategoryShimmer(context),
                      )
                    else if (state.selectedCategoryId == 0) ...[
                      SliverToBoxAdapter(
                        child: _buildSectionHeader(context, 'trending_now'.tr().toUpperCase()),
                      ),
                      SliverToBoxAdapter(
                        child: _buildHorizontalMovieList(
                          context,
                          state.trendingMovies,
                          sectionKey: 'home_trending',
                        ),
                      ),
                      if (state.topRatedMovies.isNotEmpty) ...[
                        SliverToBoxAdapter(
                          child: _buildSectionHeader(context, 'top_rated'.tr().toUpperCase()),
                        ),
                        SliverToBoxAdapter(
                          child: _buildHorizontalMovieList(
                            context,
                            state.topRatedMovies,
                            sectionKey: 'home_top_rated',
                          ),
                        ),
                      ],
                      if (state.recentMovies.isNotEmpty) ...[
                        SliverToBoxAdapter(
                          child: _buildSectionHeader(context, 'recent_movies'.tr().toUpperCase()),
                        ),
                        SliverToBoxAdapter(
                          child: _buildHorizontalMovieList(
                            context,
                            state.recentMovies,
                            sectionKey: 'home_recent',
                          ),
                        ),
                      ],
                    ] else ...[
                      SliverToBoxAdapter(
                        child: _buildSectionHeader(
                          context,
                          state.categories
                              .firstWhere(
                                (c) => c.id == state.selectedCategoryId,
                                orElse: () => state.categories.first,
                              )
                              .name
                              .toUpperCase(),
                        ),
                      ),
                      if (state.movies.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 48),
                            child: Center(
                              child: Text(
                                'no_movies_found'.tr(),
                                style: const TextStyle(color: AppTheme.steel, fontSize: 15),
                              ),
                            ),
                          ),
                        )
                      else
                        _buildSearchResultsGrid(context, state),
                    ],

                    const SliverToBoxAdapter(child: SizedBox(height: 48)),
                  ],

                  // Loading more indicator
                  if (state.isLoadingMore)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: CircularProgressIndicator(color: AppTheme.gold),
                        ),
                      ),
                    ),
                ],
              ),
            );
          } else if (state is HomeError) {
            return ErrorDisplay(
              message: state.message,
              onRetry: () => context.read<HomeCubit>().loadHomeData(),
            );
          }
          return const SizedBox();
        },
      ),
    );
  }

  // ── Search Field ──
  Widget _buildSearchField(BuildContext context) {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocusNode,
        autofocus: true,
        style: TextStyle(color: AppTheme.textPrimary(context), fontSize: 14),
        textInputAction: TextInputAction.search,
        onSubmitted: _submitSearch,
        decoration: InputDecoration(
          hintText: 'search_movies'.tr(),
          hintStyle: TextStyle(
            color: AppTheme.textSecondary(context).withOpacity(0.6),
            fontSize: 14,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    Icons.close,
                    color: AppTheme.textSecondary(context),
                    size: 18,
                  ),
                  onPressed: () {
                    _searchController.clear();
                    context.read<HomeCubit>().clearSearch();
                    setState(() {});
                  },
                )
              : null,
        ),
        onChanged: (query) {
          context.read<HomeCubit>().onSearchChanged(query);
          setState(() {});
        },
      ),
    );
  }

  // ── Hero Banner ──
  Widget _buildHeroBanner(BuildContext context, HomeLoaded state) {
    final heroMovie = state.trendingMovies.first;
    final size = MediaQuery.of(context).size;
    final isDark = AppTheme.isDark(context);
    final canvas = AppTheme.canvas(context);

    final bannerHeroTag = 'home_banner_${heroMovie.id}';
    return GestureDetector(
      onTap: () => context.push(
        '/detail/${heroMovie.id}',
        extra: DetailHeroArgs(
          heroTag: bannerHeroTag,
          posterUrl: heroMovie.backdropPath.isNotEmpty
              ? heroMovie.backdropPath
              : heroMovie.posterPath,
          backdropUrl: heroMovie.backdropPath,
          title: heroMovie.title,
        ),
      ),
      child: SizedBox(
        height: size.height * 0.48,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Backdrop image
            if (heroMovie.backdropPath.isNotEmpty)
              Hero(
                tag: bannerHeroTag,
                child: CachedNetworkImage(
                  imageUrl: heroMovie.backdropPath,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(color: AppTheme.surface(context)),
                  errorWidget: (_, __, ___) => Container(color: AppTheme.surface(context)),
                ),
              )
            else
              Container(color: AppTheme.surface(context)),

            // Cinematic vignette gradients (bottom + subtle left)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      canvas.withOpacity(0.45),
                      canvas.withOpacity(0.92),
                      canvas,
                    ],
                    stops: const [0.0, 0.42, 0.78, 1.0],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      canvas.withOpacity(0.85),
                      canvas.withOpacity(0.30),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),

            // Content overlay
            Positioned(
              bottom: 20,
              left: 20,
              right: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Rating pill + metadata
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppTheme.gold.withOpacity(0.2)
                              : AppTheme.lightSurfaceHigh.withOpacity(0.92),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isDark
                                ? AppTheme.gold.withOpacity(0.4)
                                : AppTheme.lightOutlineVariant,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.star,
                              color: AppTheme.accent(context),
                              size: 13,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              heroMovie.voteAverage.toStringAsFixed(1),
                              style: TextStyle(
                                color: AppTheme.accentText(context),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (heroMovie.releaseDate.length >= 4)
                        Text(
                          heroMovie.releaseDate.substring(0, 4),
                          style: TextStyle(
                            color: AppTheme.textSecondary(context),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 1.5,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Title
                  Text(
                    heroMovie.title.toUpperCase(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.font(
                      color: AppTheme.textPrimary(context),
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 4.0,
                      height: 1.25,
                    ),
                  ),

                  // Description
                  if (heroMovie.overview.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      heroMovie.overview,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.font(
                        color: AppTheme.textSecondary(context),
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        height: 1.45,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // CTA Buttons
                  Row(
                    children: [
                      // Play button (active #B87808)
                      Container(
                        height: 44,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.accent(context).withOpacity(0.30),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ElevatedButton.icon(
                          onPressed: () => context.push('/player/${heroMovie.id}'),
                          icon: const Icon(Icons.play_arrow, size: 20),
                          label: Text(
                            'PLAY',
                            style: AppTheme.font(
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.5,
                              fontSize: 12,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.accent(context),
                            foregroundColor: AppTheme.onAccent(context),
                            padding: const EdgeInsets.symmetric(horizontal: 28),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Watch Party button (inactive #E4DED3)
                      Container(
                        height: 44,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: isDark
                              ? null
                              : [
                                  BoxShadow(
                                    color: const Color(0xFF281800)
                                        .withOpacity(0.06),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                        ),
                        child: OutlinedButton.icon(
                          onPressed: () => context.push(
                            '/watch-together/movie/${heroMovie.id}?title=${Uri.encodeComponent(heroMovie.title)}',
                          ),
                          icon: Icon(
                            Icons.people_alt_rounded,
                            size: 18,
                            color: AppTheme.accentText(context),
                          ),
                          label: Text(
                            'WATCH PARTY',
                            style: AppTheme.font(
                              color: isDark
                                  ? AppTheme.gold
                                  : AppTheme.lightOnSurface,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.2,
                              fontSize: 12,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: isDark
                                ? Colors.transparent
                                : AppTheme.lightSurfaceContainer,
                            foregroundColor: isDark
                                ? AppTheme.gold
                                : AppTheme.lightOnSurface,
                            side: BorderSide(
                              color: isDark
                                  ? AppTheme.gold
                                  : AppTheme.lightOutlineVariant,
                              width: isDark ? 1.5 : 1.0,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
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

  // ── Category Loading Shimmer (only for movie area, keeps filter bar still) ──
  Widget _buildCategoryShimmer(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ShimmerBox(width: 140, height: 22, borderRadius: 6),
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
            itemCount: 4,
            itemBuilder: (_, _) => const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: ShimmerBox(borderRadius: 12)),
                SizedBox(height: 8),
                ShimmerBox(width: 100, height: 14, borderRadius: 4),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Section Header ──
  Widget _buildSectionHeader(BuildContext context, String title) {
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
                title,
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

  // ── Horizontal Movie List ──
  Widget _buildHorizontalMovieList(
    BuildContext context,
    List movies, {
    required String sectionKey,
  }) {
    return SizedBox(
      height: 290,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        itemCount: movies.length,
        itemBuilder: (context, index) {
          final movie = movies[index];
          final heroTag = '${sectionKey}_${movie.id}';
          return Container(
            width: 140,
            margin: const EdgeInsets.only(right: 16),
            child: MovieCard(
              movie: movie,
              heroTag: heroTag,
              onTap: () => context.push(
                '/detail/${movie.id}',
                extra: DetailHeroArgs(
                  heroTag: heroTag,
                  posterUrl: movie.posterPath,
                  backdropUrl: movie.backdropPath,
                  title: movie.title,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ── Empty Search ──
  Widget _buildEmptySearch(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off, color: AppTheme.steel.withOpacity(0.3), size: 64),
            const SizedBox(height: 16),
            Text(
              'no_movies_found'.tr(),
              style: TextStyle(color: AppTheme.steel, fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }

  // ── Search History ──
  Widget _buildSearchHistory(BuildContext context) {
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'recent_searches'.tr().toUpperCase(),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: AppTheme.accentText(context),
                    letterSpacing: 1.5,
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    await _searchHistoryService.clearHistory();
                    _loadSearchHistory();
                  },
                  child: Text(
                    'clear'.tr(),
                    style: TextStyle(
                      color: AppTheme.textSecondary(context).withOpacity(0.7),
                      fontSize: 12,
                    ),
                  ),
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
                leading: Icon(
                  Icons.history,
                  color: AppTheme.textSecondary(context).withOpacity(0.5),
                ),
                title: Text(
                  query,
                  style: TextStyle(color: AppTheme.textPrimary(context)),
                ),
                trailing: IconButton(
                  icon: Icon(
                    Icons.close,
                    size: 16,
                    color: AppTheme.textSecondary(context).withOpacity(0.4),
                  ),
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
    );
  }

  // ── Search/Category Results Grid ──
  Widget _buildSearchResultsGrid(BuildContext context, HomeLoaded state) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.55,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final movie = state.movies[index];
            final heroTag = 'home_grid_${movie.id}';
            return MovieCard(
              movie: movie,
              heroTag: heroTag,
              onTap: () => context.push(
                '/detail/${movie.id}',
                extra: DetailHeroArgs(
                  heroTag: heroTag,
                  posterUrl: movie.posterPath,
                  backdropUrl: movie.backdropPath,
                  title: movie.title,
                ),
              ),
            );
          },
          childCount: state.movies.length,
        ),
      ),
    );
  }
}
