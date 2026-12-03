import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/tv_show.dart';
import 'cinematic_backdrop.dart';
import 'shimmer_loading.dart';

class TvShowCard extends StatelessWidget {
  final TvShow tvShow;
  final VoidCallback onTap;
  final String? heroTag;

  const TvShowCard({
    super.key,
    required this.tvShow,
    required this.onTap,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final year = tvShow.firstAirDate.length >= 4
        ? tvShow.firstAirDate.substring(0, 4)
        : '';

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 140,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildPosterImage(context),

                  // Subtle bottom gradient inside poster
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          gradient: const LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [
                              Color(0x991C1A18),
                              Colors.transparent,
                            ],
                            stops: [0.0, 0.45],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Rating pill
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.black.withOpacity(0.72)
                            : AppTheme.lightSurfaceHigh.withOpacity(0.94),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.star,
                            color: AppTheme.accent(context),
                            size: 11,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            tvShow.voteAverage.toStringAsFixed(1),
                            style: AppTheme.font(
                              color: AppTheme.textPrimary(context),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            // Title (uppercase, tracked)
            Text(
              tvShow.name.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.font(
                color: AppTheme.textPrimary(context),
                fontSize: 15,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.6,
                height: 1.25,
              ),
            ),
            // Year metadata
            if (year.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                year,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.font(
                  color: AppTheme.textSecondary(context),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w400,
                  height: 1.35,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPosterImage(BuildContext context) {
    final poster = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: CachedNetworkImage(
        imageUrl: tvShow.posterPath,
        fit: BoxFit.cover,
        placeholder: (context, url) => const ShimmerBox(borderRadius: 12),
        errorWidget: (context, url, error) => Container(
          color: AppTheme.surface(context),
          child: Icon(
            Icons.tv,
            color: AppTheme.textSecondary(context).withOpacity(0.3),
            size: 32,
          ),
        ),
      ),
    );

    if (heroTag == null || heroTag!.isEmpty) return poster;

    return Hero(
      tag: heroTag!,
      flightShuttleBuilder: posterToBackdropFlightShuttle,
      child: poster,
    );
  }
}
