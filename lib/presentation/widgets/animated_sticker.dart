import 'dart:math' as math;
import 'package:flutter/material.dart';

enum StickerMotion { bounce, wobble, pulse, shake, floatUp, spinPop }

class AnimatedStickerSpec {
  final String id;
  final String emoji;
  final String gifUrl;
  final String label;
  final String category;
  final Color accentColor;
  final StickerMotion motion;

  const AnimatedStickerSpec({
    required this.id,
    required this.emoji,
    required this.gifUrl,
    required this.label,
    required this.category,
    required this.accentColor,
    required this.motion,
  });
}

/// Built-in animated GIF sticker catalog (Google Noto Animated Emoji GIFs
/// with animated emoji fallback if offline).
class AnimatedStickerCatalog {
  AnimatedStickerCatalog._();

  static const List<String> categories = ['Trending', 'Moods', 'Movie Night'];

  static const List<AnimatedStickerSpec> all = [
    // Trending
    AnimatedStickerSpec(
      id: 'lol_bounce',
      emoji: '😂',
      gifUrl: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f602/512.gif',
      label: 'LMAO',
      category: 'Trending',
      accentColor: Color(0xFFFFC107),
      motion: StickerMotion.bounce,
    ),
    AnimatedStickerSpec(
      id: 'fire_hype',
      emoji: '🔥',
      gifUrl: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f525/512.gif',
      label: 'FIRE',
      category: 'Trending',
      accentColor: Color(0xFFFF5722),
      motion: StickerMotion.pulse,
    ),
    AnimatedStickerSpec(
      id: 'mind_blown',
      emoji: '🤯',
      gifUrl: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f92f/512.gif',
      label: 'MIND BLOWN',
      category: 'Trending',
      accentColor: Color(0xFF9C27B0),
      motion: StickerMotion.shake,
    ),
    AnimatedStickerSpec(
      id: 'heart_float',
      emoji: '❤️‍🔥',
      gifUrl: 'https://fonts.gstatic.com/s/e/notoemoji/latest/2764_fe0f_200d_1f525/512.gif',
      label: 'LOVE IT',
      category: 'Trending',
      accentColor: Color(0xFFE91E63),
      motion: StickerMotion.pulse,
    ),

    // Moods
    AnimatedStickerSpec(
      id: 'cry_wobble',
      emoji: '😭',
      gifUrl: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f62d/512.gif',
      label: 'SOBBING',
      category: 'Moods',
      accentColor: Color(0xFF2196F3),
      motion: StickerMotion.wobble,
    ),
    AnimatedStickerSpec(
      id: 'shock_shake',
      emoji: '😱',
      gifUrl: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f631/512.gif',
      label: 'WHAT?!',
      category: 'Moods',
      accentColor: Color(0xFFFF9800),
      motion: StickerMotion.shake,
    ),
    AnimatedStickerSpec(
      id: 'sus_sideeye',
      emoji: '🤨',
      gifUrl: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f928/512.gif',
      label: 'SUS',
      category: 'Moods',
      accentColor: Color(0xFF00BCD4),
      motion: StickerMotion.wobble,
    ),
    AnimatedStickerSpec(
      id: 'heart_eyes',
      emoji: '😍',
      gifUrl: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f60d/512.gif',
      label: 'OBSESSED',
      category: 'Moods',
      accentColor: Color(0xFFFF4081),
      motion: StickerMotion.bounce,
    ),

    // Movie Night
    AnimatedStickerSpec(
      id: 'popcorn_pop',
      emoji: '🍿',
      gifUrl: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f37f/512.gif',
      label: 'POPCORN',
      category: 'Movie Night',
      accentColor: Color(0xFFD4A843),
      motion: StickerMotion.bounce,
    ),
    AnimatedStickerSpec(
      id: 'shh_spoiler',
      emoji: '🤫',
      gifUrl: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f92b/512.gif',
      label: 'NO SPOILERS',
      category: 'Movie Night',
      accentColor: Color(0xFF607D8B),
      motion: StickerMotion.wobble,
    ),
    AnimatedStickerSpec(
      id: 'clap_cinema',
      emoji: '👏',
      gifUrl: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f44f/512.gif',
      label: 'CINEMA',
      category: 'Movie Night',
      accentColor: Color(0xFF4CAF50),
      motion: StickerMotion.spinPop,
    ),
    AnimatedStickerSpec(
      id: 'ghost_scary',
      emoji: '👻',
      gifUrl: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f47b/512.gif',
      label: 'SPOOKY',
      category: 'Movie Night',
      accentColor: Color(0xFF7C4DFF),
      motion: StickerMotion.floatUp,
    ),
  ];

  static AnimatedStickerSpec? findById(String? id) {
    if (id == null) return null;
    for (final s in all) {
      if (s.id == id) return s;
    }
    return null;
  }

  static List<AnimatedStickerSpec> byCategory(String category) =>
      all.where((s) => s.category == category).toList();
}

/// Continuously animated TikTok-style moving sticker widget.
class AnimatedStickerWidget extends StatefulWidget {
  final AnimatedStickerSpec spec;
  final double size;
  final bool showLabel;

  const AnimatedStickerWidget({
    super.key,
    required this.spec,
    this.size = 64,
    this.showLabel = true,
  });

  @override
  State<AnimatedStickerWidget> createState() => _AnimatedStickerWidgetState();
}

class _AnimatedStickerWidgetState extends State<AnimatedStickerWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final t = _ctrl.value * 2 * math.pi;
        double dx = 0;
        double dy = 0;
        double scale = 1.0;
        double angle = 0;

        switch (widget.spec.motion) {
          case StickerMotion.bounce:
            dy = -math.sin(t).abs() * (widget.size * 0.14);
            scale = 1.0 + math.sin(t * 2) * 0.06;
            break;
          case StickerMotion.wobble:
            angle = math.sin(t) * 0.18;
            dx = math.sin(t) * 3.0;
            break;
          case StickerMotion.pulse:
            scale = 1.0 + math.sin(t) * 0.14;
            break;
          case StickerMotion.shake:
            dx = math.sin(t * 3) * 4.5;
            angle = math.sin(t * 3) * 0.08;
            break;
          case StickerMotion.floatUp:
            dy = math.sin(t) * (widget.size * 0.10);
            scale = 0.96 + math.cos(t) * 0.06;
            break;
          case StickerMotion.spinPop:
            scale = 1.0 + math.sin(t * 2) * 0.12;
            angle = math.sin(t) * 0.12;
            break;
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Transform.translate(
              offset: Offset(dx, dy),
              child: Transform.rotate(
                angle: angle,
                child: Transform.scale(
                  scale: scale,
                  child: Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          widget.spec.accentColor.withValues(alpha: 0.30),
                          widget.spec.accentColor.withValues(alpha: 0.04),
                        ],
                      ),
                    ),
                    alignment: Alignment.center,
                    child: ClipOval(
                      child: Image.network(
                        widget.spec.gifUrl,
                        width: widget.size * 0.86,
                        height: widget.size * 0.86,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => Text(
                          widget.spec.emoji,
                          style: TextStyle(fontSize: widget.size * 0.58),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (widget.showLabel) ...[
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: widget.spec.accentColor.withValues(alpha: 0.90),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  widget.spec.label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
