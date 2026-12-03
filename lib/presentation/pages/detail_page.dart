import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/movie.dart';
import '../../domain/entities/wishlist_item.dart';
import '../../injection_container.dart';
import '../cubits/movie_detail_cubit.dart';
import '../cubits/movie_detail_state.dart';
import '../cubits/wishlist_cubit.dart';
import '../cubits/wishlist_state.dart';
import '../widgets/cinematic_backdrop.dart';
import '../widgets/error_display.dart';
import '../widgets/shimmer_loading.dart';

class DetailPage extends StatefulWidget {
  final int movieId;
  final DetailHeroArgs? heroArgs;

  const DetailPage({super.key, required this.movieId, this.heroArgs});

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final expandedHeight = MediaQuery.of(context).size.height * 0.5;

    return BlocProvider(
      create: (_) => sl<MovieDetailCubit>()..loadMovieDetail(widget.movieId),
      child: Scaffold(
        body: BlocBuilder<MovieDetailCubit, MovieDetailState>(
          builder: (context, state) {
            if (state is MovieDetailLoading) {
              if (widget.heroArgs != null) {
                return CustomScrollView(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  slivers: [
                    SliverAppBar(
                      expandedHeight: expandedHeight,
                      pinned: true,
                      stretch: true,
                      backgroundColor:
                          Theme.of(context).scaffoldBackgroundColor,
                      flexibleSpace: FlexibleSpaceBar(
                        collapseMode: CollapseMode.pin,
                        stretchModes: const [
                          StretchMode.zoomBackground,
                          StretchMode.blurBackground,
                        ],
                        background: CinematicParallaxBackdrop(
                          scrollController: _scrollController,
                          expandedHeight: expandedHeight,
                          heroTag: widget.heroArgs!.heroTag,
                          initialImageUrl: widget.heroArgs!.posterUrl,
                          backdropUrl: widget.heroArgs!.backdropUrl,
                          title: widget.heroArgs!.title,
                        ),
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: DetailShimmerLoading(),
                    ),
                  ],
                );
              }
              return const DetailShimmerLoading(includeBackdrop: true);
            } else if (state is MovieDetailLoaded) {
              final movie = state.movie;
              final textColor =
                  Theme.of(context).textTheme.bodyLarge?.color ?? Colors.white;

              return CustomScrollView(
                controller: _scrollController,
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  SliverAppBar(
                    expandedHeight: expandedHeight,
                    pinned: true,
                    stretch: true,
                    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                    flexibleSpace: FlexibleSpaceBar(
                      collapseMode: CollapseMode.pin,
                      stretchModes: const [
                        StretchMode.zoomBackground,
                        StretchMode.blurBackground,
                      ],
                      background: CinematicParallaxBackdrop(
                        scrollController: _scrollController,
                        expandedHeight: expandedHeight,
                        heroTag: widget.heroArgs?.heroTag,
                        initialImageUrl:
                            widget.heroArgs?.posterUrl.isNotEmpty == true
                                ? widget.heroArgs!.posterUrl
                                : movie.posterPath,
                        backdropUrl: movie.backdropPath,
                        trailerKey: movie.trailerKey,
                        title: movie.title,
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            movie.title,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Text(
                                movie.releaseDate.substring(0, 4), // Year only
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(width: 16),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: textColor.withOpacity(0.5),
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  '${movie.runtime}m',
                                  style: TextStyle(
                                    color: textColor,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              const Icon(
                                Icons.star,
                                color: Colors.amber,
                                size: 16,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                movie.voteAverage.toStringAsFixed(1),
                                style: TextStyle(
                                  color: textColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 54,
                                  child: ElevatedButton(
                                    onPressed: () {
                                      context.push('/player/${widget.movieId}');
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.isDark(context)
                                          ? AppTheme.goldLight
                                          : AppTheme.lightPrimaryContainer,
                                      foregroundColor: AppTheme.onAccent(context),
                                      elevation: 0,
                                      shape: const StadiumBorder(),
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          const Icon(Icons.play_arrow, size: 24),
                                          const SizedBox(width: 8),
                                          Text(
                                            'play_now'.tr().toUpperCase(),
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 1.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              BlocBuilder<WishlistCubit, WishlistState>(
                                builder: (context, wishlistState) {
                                  final isSaved = wishlistState.isWishlisted(
                                    movie.id,
                                    type: WishlistMediaType.movie,
                                  );
                                  return SizedBox(
                                    width: 54,
                                    height: 54,
                                    child: Material(
                                      color: isSaved
                                          ? AppTheme.accent(context)
                                              .withValues(alpha: 0.18)
                                          : AppTheme.surfaceHigh(context),
                                      shape: CircleBorder(
                                        side: isSaved
                                            ? BorderSide(
                                                color:
                                                    AppTheme.accent(context),
                                              )
                                            : AppTheme.isDark(context)
                                                ? BorderSide.none
                                                : const BorderSide(
                                                    color: AppTheme
                                                        .lightOutlineVariant,
                                                  ),
                                      ),
                                      child: InkWell(
                                        customBorder: const CircleBorder(),
                                        onTap: () {
                                          final movieItem = Movie(
                                            id: movie.id,
                                            title: movie.title,
                                            posterPath: movie.posterPath,
                                            backdropPath: movie.backdropPath,
                                            voteAverage: movie.voteAverage,
                                            releaseDate: movie.releaseDate,
                                            overview: movie.overview,
                                            runtime: movie.runtime,
                                          );
                                          context
                                              .read<WishlistCubit>()
                                              .toggleWishlist(
                                                WishlistItem.fromMovie(
                                                  movieItem,
                                                ),
                                              );
                                          ScaffoldMessenger.of(context)
                                            ..hideCurrentSnackBar()
                                            ..showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  isSaved
                                                      ? 'removed_from_wishlist'
                                                          .tr()
                                                      : 'added_to_wishlist'
                                                          .tr(),
                                                ),
                                                duration: const Duration(
                                                  seconds: 2,
                                                ),
                                              ),
                                            );
                                        },
                                        child: Center(
                                          child: Icon(
                                            isSaved
                                                ? Icons.bookmark_rounded
                                                : Icons.bookmark_border_rounded,
                                            color: AppTheme.isDark(context)
                                                ? AppTheme.goldLight
                                                : AppTheme.lightPrimary,
                                            size: 24,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 54,
                                height: 54,
                                child: Material(
                                  color: AppTheme.surfaceHigh(context),
                                  shape: CircleBorder(
                                    side: AppTheme.isDark(context)
                                        ? BorderSide.none
                                        : const BorderSide(
                                            color: AppTheme.lightOutlineVariant,
                                          ),
                                  ),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: () {
                                      context.push(
                                        '/watch-together/movie/${widget.movieId}?title=${Uri.encodeComponent(movie.title)}',
                                      );
                                    },
                                    child: Center(
                                      child: Icon(
                                        Icons.people_alt_rounded,
                                        color: AppTheme.isDark(context)
                                            ? AppTheme.goldLight
                                            : AppTheme.lightPrimary,
                                        size: 24,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 32),
                          Text(
                            'overview'.tr(),
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).textTheme.titleLarge?.color,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            movie.overview,
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).textTheme.bodyMedium?.color,
                              fontSize: 15,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 24),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: movie.genres
                                .map(
                                  (genre) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: textColor.withOpacity(0.1),
                                      border: Border.all(
                                        color: textColor.withOpacity(0.2),
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      genre,
                                      style: TextStyle(
                                        color: textColor,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: 48), // Bottom padding
                        ],
                      ),
                    ),
                  ),
                ],
              );
            } else if (state is MovieDetailError) {
              return ErrorDisplay(
                message: state.message,
                onRetry: () {
                  context.read<MovieDetailCubit>().loadMovieDetail(widget.movieId);
                },
              );
            }
            return const SizedBox();
          },
        ),
      ),
    );
  }
}
