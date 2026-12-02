import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import '../../core/utils/ringtone.dart';
import '../../data/datasources/room_remote_data_source.dart';

/// Displays floating emoji reactions rising over the video player with
/// synthesized sound effects whenever any room member sends a live reaction.
class FloatingReactionsOverlay extends StatefulWidget {
  final Stream<LiveReactionEvent> reactions;

  const FloatingReactionsOverlay({super.key, required this.reactions});

  @override
  State<FloatingReactionsOverlay> createState() =>
      _FloatingReactionsOverlayState();
}

class _FloatingReactionsOverlayState extends State<FloatingReactionsOverlay> {
  final List<_ActiveReaction> _active = [];
  StreamSubscription<LiveReactionEvent>? _sub;
  final math.Random _rng = math.Random();

  @override
  void initState() {
    super.initState();
    _sub = widget.reactions.listen(_onReaction, onError: (_) {});
  }

  @override
  void didUpdateWidget(covariant FloatingReactionsOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reactions != widget.reactions) {
      _sub?.cancel();
      _sub = widget.reactions.listen(_onReaction, onError: (_) {});
    }
  }

  void _onReaction(LiveReactionEvent event) {
    if (!mounted) return;
    playReactionSound(event.emoji);
    final item = _ActiveReaction(
      key: UniqueKey(),
      emoji: event.emoji,
      senderName: event.senderName,
      xFactor: 0.55 + _rng.nextDouble() * 0.35, // Right side of player
      swayAmplitude: 14 + _rng.nextDouble() * 18,
      swayPhase: _rng.nextDouble() * math.pi * 2,
    );
    setState(() => _active.add(item));
  }

  void _remove(Key key) {
    if (!mounted) return;
    setState(() => _active.removeWhere((e) => e.key == key));
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_active.isEmpty) return const SizedBox.shrink();
    return PointerInterceptor(
      child: IgnorePointer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Stack(
              children: _active
                  .map(
                    (item) => _FloatingReactionBubble(
                      key: item.key,
                      item: item,
                      areaWidth: constraints.maxWidth,
                      areaHeight: constraints.maxHeight,
                      onDone: () => _remove(item.key),
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ),
    );
  }
}

class _ActiveReaction {
  final Key key;
  final String emoji;
  final String senderName;
  final double xFactor;
  final double swayAmplitude;
  final double swayPhase;

  const _ActiveReaction({
    required this.key,
    required this.emoji,
    required this.senderName,
    required this.xFactor,
    required this.swayAmplitude,
    required this.swayPhase,
  });
}

class _FloatingReactionBubble extends StatefulWidget {
  final _ActiveReaction item;
  final double areaWidth;
  final double areaHeight;
  final VoidCallback onDone;

  const _FloatingReactionBubble({
    super.key,
    required this.item,
    required this.areaWidth,
    required this.areaHeight,
    required this.onDone,
  });

  @override
  State<_FloatingReactionBubble> createState() =>
      _FloatingReactionBubbleState();
}

class _FloatingReactionBubbleState extends State<_FloatingReactionBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onDone();
        }
      });
    _ctrl.forward();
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
      builder: (context, _) {
        final t = _ctrl.value;
        final rise = Curves.easeOut.transform(t);
        final startY = (widget.areaHeight - 90).clamp(60.0, widget.areaHeight);
        final top = startY - rise * (widget.areaHeight * 0.55);
        final sway =
            math.sin(t * math.pi * 3 + widget.item.swayPhase) *
            widget.item.swayAmplitude;
        final left =
            (widget.areaWidth * widget.item.xFactor + sway).clamp(
              12.0,
              math.max(12.0, widget.areaWidth - 80.0),
            ).toDouble();

        final scale = t < 0.15
            ? Curves.elasticOut.transform((t / 0.15).clamp(0.0, 1.0)) * 1.15
            : 1.0 + t * 0.15;
        final opacity = t < 0.72
            ? 1.0
            : (1.0 - (t - 0.72) / 0.28).clamp(0.0, 1.0);

        return Positioned(
          left: left,
          top: top,
          child: Opacity(
            opacity: opacity,
            child: Transform.scale(
              scale: scale,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.item.emoji,
                    style: const TextStyle(fontSize: 34),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      widget.item.senderName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
