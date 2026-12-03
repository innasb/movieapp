import 'dart:ui';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'trailer_dialog.dart';

/// Arguments passed via GoRouter `extra` to enable seamless Hero transitions
/// from a card's poster to the detail page backdrop even while details load.
class DetailHeroArgs {
  final String heroTag;
  final String posterUrl;
  final String backdropUrl;
  final String title;

  const DetailHeroArgs({
    required this.heroTag,
    this.posterUrl = '',
    this.backdropUrl = '',
    this.title = '',
  });
}

/// Builds a smooth `Hero` flight shuttle that morphs rounded poster corners
/// into a full-bleed detail backdrop on push, and crossfades/morphs the
/// backdrop back into the rounded movie-card poster on pop.
Widget posterToBackdropFlightShuttle(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection flightDirection,
  BuildContext fromHeroContext,
  BuildContext toHeroContext,
) {
  final Hero fromHero = fromHeroContext.widget as Hero;
  final Hero toHero = toHeroContext.widget as Hero;
  final bool isPush = flightDirection == HeroFlightDirection.push;

  // On push (0 -> 1): card poster underneath, detail backdrop fading in on top.
  // On pop  (1 -> 0): card poster (toHero) underneath, detail backdrop (fromHero) fading out on top.
  final Widget posterChild = isPush ? fromHero.child : toHero.child;
  final Widget backdropChild = isPush ? toHero.child : fromHero.child;

  return AnimatedBuilder(
    animation: animation,
    builder: (context, _) {
      final t = Curves.easeInOutCubic.transform(animation.value);
      final radius = BorderRadius.lerp(
        BorderRadius.circular(12),
        BorderRadius.zero,
        t,
      )!;
      return ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            posterChild,
            Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: backdropChild,
            ),
          ],
        ),
      );
    },
  );
}

/// A cinematic detail-page backdrop with:
/// - Immediate `Hero` poster-to-backdrop morphing (even before API details finish loading)
/// - Smooth crossfade from cached poster to high-res landscape backdrop once loaded
/// - Scroll-driven parallax offset, subtle zoom, and dynamic scrim darkening
/// - Bottom glassmorphic blur transition into the scaffold background
class CinematicParallaxBackdrop extends StatelessWidget {
  final ScrollController scrollController;
  final double expandedHeight;
  final String? heroTag;
  final String initialImageUrl;
  final String backdropUrl;
  final String? trailerKey;
  final String title;

  const CinematicParallaxBackdrop({
    super.key,
    required this.scrollController,
    required this.expandedHeight,
    this.heroTag,
    this.initialImageUrl = '',
    this.backdropUrl = '',
    this.trailerKey,
    this.title = '',
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = Theme.of(context).scaffoldBackgroundColor;

    return AnimatedBuilder(
      animation: scrollController,
      builder: (context, _) {
        final offset = scrollController.hasClients ? scrollController.offset : 0.0;
        final clampedPositive = offset.clamp(0.0, expandedHeight);
        final progress =
            expandedHeight > 0 ? (clampedPositive / expandedHeight).clamp(0.0, 1.0) : 0.0;

        // Parallax: backdrop moves down at 0.45x of scroll speed relative to the
        // SliverAppBar, creating a ~0.55x slower cinematic scroll rate.
        final parallaxY = clampedPositive * 0.45;
        // Subtle zoom-in depth as user scrolls down.
        final scale = 1.0 + progress * 0.08;
        // Trailer button drifts slightly slower and fades out cleanly before collapse.
        final trailerOpacity = (1.0 - progress * 2.4).clamp(0.0, 1.0);
        final trailerOffsetY = clampedPositive * 0.22;

        return Stack(
          fit: StackFit.expand,
          children: [
            // Parallax-transformed image layer
            Transform.translate(
              offset: Offset(0, parallaxY),
              child: Transform.scale(
                scale: scale,
                alignment: Alignment.center,
                child: _buildHeroImage(context),
              ),
            ),

            // Top-to-bottom cinematic vignette that deepens slightly on scroll
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.12 + progress * 0.38),
                        Colors.black.withValues(alpha: progress * 0.25),
                        bgColor,
                      ],
                      stops: const [0.0, 0.5, 1.0],
                    ),
                  ),
                ),
              ),
            ),

            // Glassmorphism blur blend at the bottom of the backdrop
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: 80,
              child: IgnorePointer(
                child: ClipRRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [bgColor, bgColor.withValues(alpha: 0.0)],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Trailer play button with its own parallax layer & fade-out
            if (trailerKey != null && trailerKey!.isNotEmpty && trailerOpacity > 0.01)
              Center(
                child: Transform.translate(
                  offset: Offset(0, trailerOffsetY),
                  child: Opacity(
                    opacity: trailerOpacity,
                    child: TrailerBackdropButton(
                      trailerKey: trailerKey!,
                      title: title,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildHeroImage(BuildContext context) {
    final hasInitial = initialImageUrl.isNotEmpty;
    final hasBackdrop = backdropUrl.isNotEmpty;
    final showCrossfade = hasInitial && hasBackdrop && initialImageUrl != backdropUrl;

    Widget imageLayer;
    if (showCrossfade) {
      imageLayer = Stack(
        fit: StackFit.expand,
        children: [
          CachedNetworkImage(
            imageUrl: initialImageUrl,
            fit: BoxFit.cover,
            placeholder: (context, url) => Container(color: Colors.grey[900]),
            errorWidget: (context, url, error) => Container(color: Colors.grey[900]),
          ),
          CachedNetworkImage(
            imageUrl: backdropUrl,
            fit: BoxFit.cover,
            fadeInDuration: const Duration(milliseconds: 420),
            placeholder: (context, url) => const SizedBox.shrink(),
            errorWidget: (context, url, error) => const SizedBox.shrink(),
          ),
        ],
      );
    } else {
      final url = hasBackdrop ? backdropUrl : initialImageUrl;
      imageLayer = url.isNotEmpty
          ? CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              placeholder: (context, url) => Container(color: Colors.grey[900]),
              errorWidget: (context, url, error) => Container(color: Colors.grey[900]),
            )
          : Container(color: Colors.grey[900]);
    }

    if (heroTag == null || heroTag!.isEmpty) {
      return imageLayer;
    }

    return Hero(
      tag: heroTag!,
      flightShuttleBuilder: posterToBackdropFlightShuttle,
      child: imageLayer,
    );
  }
}
