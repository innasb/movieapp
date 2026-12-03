import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/tv_show.dart';
import '../../domain/entities/wishlist_item.dart';
import '../../injection_container.dart';
import '../cubits/tv_show_detail_cubit.dart';
import '../cubits/tv_show_detail_state.dart';
import '../cubits/wishlist_cubit.dart';
import '../cubits/wishlist_state.dart';
import '../widgets/cinematic_backdrop.dart';
import '../widgets/error_display.dart';
import '../widgets/shimmer_loading.dart';
import '../../domain/entities/season.dart';
import '../../domain/entities/episode.dart';

class TvShowDetailPage extends StatefulWidget {
  final int tvShowId;
  final DetailHeroArgs? heroArgs;

  const TvShowDetailPage({super.key, required this.tvShowId, this.heroArgs});

  @override
  State<TvShowDetailPage> createState() => _TvShowDetailPageState();
}

class _TvShowDetailPageState extends State<TvShowDetailPage> {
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
      create: (_) =>
          sl<TvShowDetailCubit>()..loadTvShowDetail(widget.tvShowId),
      child: Scaffold(
        body: BlocBuilder<TvShowDetailCubit, TvShowDetailState>(
          builder: (context, state) {
            if (state is TvShowDetailLoading || state is TvShowDetailInitial) {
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
            } else if (state is TvShowDetailLoaded) {
              final tvShow = state.tvShow;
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
                                : tvShow.posterPath,
                        backdropUrl: tvShow.backdropPath,
                        trailerKey: tvShow.trailerKey,
                        title: tvShow.name,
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
                            tvShow.name,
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
                                tvShow.firstAirDate.isNotEmpty 
                                  ? tvShow.firstAirDate.substring(0, 4) 
                                  : '',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(width: 16),
                              const Icon(
                                Icons.star,
                                color: Colors.amber,
                                size: 16,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                tvShow.voteAverage.toStringAsFixed(1),
                                style: TextStyle(
                                  color: textColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: tvShow.genres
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
                          
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 54,
                                  child: ElevatedButton(
                                    onPressed: () {
                                      final ep = state.currentSeasonEpisodes.isNotEmpty
                                          ? state.currentSeasonEpisodes.first.episodeNumber
                                          : 1;
                                        context.push(
                                          '/player/tv/${widget.tvShowId}/${state.selectedSeasonNumber}/$ep',
                                        );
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
                                            'PLAY EP ${state.currentSeasonEpisodes.isNotEmpty ? state.currentSeasonEpisodes.first.episodeNumber : 1}',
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
                                    tvShow.id,
                                    type: WishlistMediaType.tv,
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
                                          final tvShowItem =
                                              WishlistItem.fromTvShow(
                                            TvShow(
                                              id: tvShow.id,
                                              name: tvShow.name,
                                              posterPath: tvShow.posterPath,
                                              backdropPath: tvShow.backdropPath,
                                              voteAverage: tvShow.voteAverage,
                                              firstAirDate: tvShow.firstAirDate,
                                            ),
                                            overview: tvShow.overview,
                                          );
                                          context
                                              .read<WishlistCubit>()
                                              .toggleWishlist(tvShowItem);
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
                                      context.push('/watch-together/tv/${widget.tvShowId}');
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

                          const SizedBox(height: 24),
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
                            tvShow.overview,
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).textTheme.bodyMedium?.color,
                              fontSize: 15,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 32),
                          
                          // SEASONS DROPDOWN
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'episodes'.tr(),
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).textTheme.titleLarge?.color,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (tvShow.seasons.isNotEmpty)
                                DropdownButton<int>(
                                  value: state.selectedSeasonNumber,
                                  dropdownColor: Theme.of(context).scaffoldBackgroundColor,
                                  underline: Container(),
                                  icon: Icon(Icons.keyboard_arrow_down, color: textColor),
                                  items: tvShow.seasons.map((Season season) {
                                    return DropdownMenuItem<int>(
                                      value: season.seasonNumber,
                                      child: Text(
                                        season.name,
                                        style: TextStyle(color: textColor),
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (int? newValue) {
                                      if (newValue != null && newValue != state.selectedSeasonNumber) {
                                        context.read<TvShowDetailCubit>().loadSeasonEpisodes(widget.tvShowId, newValue);
                                      }
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                  
                  // EPISODES LIST
                  if (state.isEpisodesLoading)
                     const SliverToBoxAdapter(
                       child: Center(
                         child: Padding(
                           padding: EdgeInsets.all(32.0),
                           child: CircularProgressIndicator(color: Color(0xFFD4A843)),
                         ),
                       ),
                     )
                  else if (state.currentSeasonEpisodes.isEmpty)
                     SliverToBoxAdapter(
                       child: Center(
                         child: Padding(
                           padding: const EdgeInsets.all(32.0),
                           child: Text(
                             'No episodes available.',
                             style: TextStyle(color: textColor.withOpacity(0.5)),
                           ),
                         ),
                       ),
                     )
                  else
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final episode = state.currentSeasonEpisodes[index];
                          return _buildEpisodeItem(context, episode, widget.tvShowId, state.selectedSeasonNumber);
                        },
                        childCount: state.currentSeasonEpisodes.length,
                      ),
                    ),
                    
                  const SliverToBoxAdapter(child: SizedBox(height: 48)),
                ],
              );
            } else if (state is TvShowDetailError) {
              return ErrorDisplay(
                message: state.message,
                onRetry: () {
                  context.read<TvShowDetailCubit>().loadTvShowDetail(widget.tvShowId);
                },
              );
            }
            return const SizedBox();
          },
        ),
      ),
    );
  }

  Widget _buildEpisodeItem(BuildContext context, Episode episode, int tvId, int seasonNumber) {
    final textColor = Theme.of(context).textTheme.bodyLarge?.color ?? Colors.white;
    return InkWell(
      onTap: () {
        // Launch PlayerPage with TV Show config
        context.push('/player/tv/$tvId/$seasonNumber/${episode.episodeNumber}');
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Episode Thumbnail
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 120,
                height: 68,
                child: CachedNetworkImage(
                  imageUrl: episode.stillPath,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(color: Colors.grey[900]),
                  errorWidget: (context, url, error) => Container(
                    color: Colors.grey[900],
                    child: const Icon(Icons.tv, color: Colors.white54),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            // Episode Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${episode.episodeNumber}. ${episode.name}',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    episode.overview,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textColor.withOpacity(0.7),
                      fontSize: 13,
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
