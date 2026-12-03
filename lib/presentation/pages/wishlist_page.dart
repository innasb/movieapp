import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/wishlist_item.dart';
import '../cubits/wishlist_cubit.dart';
import '../cubits/wishlist_state.dart';
import '../widgets/movie_card.dart';
import '../widgets/tv_show_card.dart';
import '../widgets/cinematic_backdrop.dart';

class WishlistPage extends StatelessWidget {
  const WishlistPage({super.key});

  Future<void> _confirmClear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.surface(context),
        title: Text(
          'clear_wishlist'.tr(),
          style: AppTheme.font(
            color: AppTheme.textPrimary(context),
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'clear_wishlist_confirm'.tr(),
          style: AppTheme.font(
            color: AppTheme.textSecondary(context),
            fontSize: 14,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'cancel'.tr(),
              style: AppTheme.font(color: AppTheme.textSecondary(context)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'clear'.tr(),
              style: AppTheme.font(
                color: AppTheme.accentText(context),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      context.read<WishlistCubit>().clearWishlist();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'wishlist'.tr().toUpperCase(),
          style: AppTheme.font(
            color: AppTheme.accentText(context),
            fontWeight: FontWeight.w700,
            letterSpacing: 2.5,
            fontSize: 20,
          ),
        ),
        actions: [
          BlocBuilder<WishlistCubit, WishlistState>(
            builder: (context, state) {
              if (state.items.isEmpty) return const SizedBox.shrink();
              return IconButton(
                tooltip: 'clear_wishlist'.tr(),
                icon: Icon(
                  Icons.delete_sweep_outlined,
                  color: isDark ? Colors.white70 : AppTheme.lightOnSurface,
                ),
                onPressed: () => _confirmClear(context),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: BlocBuilder<WishlistCubit, WishlistState>(
        builder: (context, state) {
          if (state.items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceHigh(context),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppTheme.border(context)),
                      ),
                      child: Icon(
                        Icons.bookmark_border_rounded,
                        size: 38,
                        color: AppTheme.accentText(context),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'wishlist_empty'.tr(),
                      textAlign: TextAlign.center,
                      style: AppTheme.font(
                        color: AppTheme.textPrimary(context),
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'wishlist_empty_desc'.tr(),
                      textAlign: TextAlign.center,
                      style: AppTheme.font(
                        color: AppTheme.textSecondary(context),
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 170,
              childAspectRatio: 0.56,
              crossAxisSpacing: 14,
              mainAxisSpacing: 18,
            ),
            itemCount: state.items.length,
            itemBuilder: (context, index) {
              final item = state.items[index];
              final isTv = item.type == WishlistMediaType.tv;
              return Stack(
                children: [
                  Positioned.fill(
                    child: isTv
                        ? TvShowCard(
                            tvShow: item.toTvShow(),
                            heroTag: 'wishlist_tv_${item.id}',
                            onTap: () => context.push(
                              '/tv_detail/${item.id}',
                              extra: DetailHeroArgs(
                                heroTag: 'wishlist_tv_${item.id}',
                                posterUrl: item.posterPath,
                                backdropUrl: item.backdropPath,
                                title: item.title,
                              ),
                            ),
                          )
                        : MovieCard(
                            movie: item.toMovie(),
                            heroTag: 'wishlist_movie_${item.id}',
                            onTap: () => context.push(
                              '/detail/${item.id}',
                              extra: DetailHeroArgs(
                                heroTag: 'wishlist_movie_${item.id}',
                                posterUrl: item.posterPath,
                                backdropUrl: item.backdropPath,
                                title: item.title,
                              ),
                            ),
                          ),
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Material(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.72)
                          : AppTheme.lightSurfaceHigh.withValues(alpha: 0.94),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () {
                          context.read<WishlistCubit>().removeFromWishlist(
                                item.id,
                                type: item.type,
                              );
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(
                            Icons.bookmark_rounded,
                            size: 16,
                            color: AppTheme.accent(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
