import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Native Flutter implementation of the animated Watchy logo.
///
/// Renders the squircle container, pulsing radial amber aura, animated border
/// draw, double overlapping play chevrons with laser glow + tracking spark,
/// and the "watchy" wordmark on a 512x512 virtual canvas.
class WatchyAnimatedLogo extends StatefulWidget {
  const WatchyAnimatedLogo({
    super.key,
    this.size = 280,
    this.repeat = true,
  });

  final double size;
  final bool repeat;

  @override
  State<WatchyAnimatedLogo> createState() => _WatchyAnimatedLogoState();
}

class _WatchyAnimatedLogoState extends State<WatchyAnimatedLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4500),
    );
    if (widget.repeat) {
      _controller.repeat();
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final watchStyle = GoogleFonts.plusJakartaSans(
      fontSize: 58,
      fontWeight: FontWeight.w800,
      letterSpacing: -1,
      color: Colors.white,
    );
    final yStyle = GoogleFonts.plusJakartaSans(
      fontSize: 58,
      fontWeight: FontWeight.w800,
      letterSpacing: -1,
      color: const Color(0xFFE89A1C),
    );

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _WatchyLogoPainter(
            animation: _controller,
            watchStyle: watchStyle,
            yStyle: yStyle,
          ),
        ),
      ),
    );
  }
}

class _WatchyLogoPainter extends CustomPainter {
  _WatchyLogoPainter({
    required this.animation,
    required this.watchStyle,
    required this.yStyle,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final TextStyle watchStyle;
  final TextStyle yStyle;

  static const Cubic _easeDraw = Cubic(0.4, 0.0, 0.2, 1.0);
  static const Cubic _easeInOut = Curves.easeInOut;

  static final Path _baseChevronPath = _buildBaseChevronPath();
  static final Path _leadChevronPath = _buildLeadChevronPath();

  static Path _buildBaseChevronPath() {
    return Path()
      ..moveTo(0, 10)
      ..cubicTo(0, 3.2, 7.2, -1, 13.2, 2.3)
      ..lineTo(132, 68.3)
      ..cubicTo(137.6, 71.4, 137.6, 79.6, 132, 82.7)
      ..lineTo(13.2, 148.7)
      ..cubicTo(7.2, 152, 0, 147.8, 0, 141)
      ..close();
  }

  static Path _buildLeadChevronPath() {
    return Path()
      ..moveTo(68, 10)
      ..cubicTo(68, 3.2, 75.2, -1, 81.2, 2.3)
      ..lineTo(200, 68.3)
      ..cubicTo(205.6, 71.4, 205.6, 79.6, 200, 82.7)
      ..lineTo(81.2, 148.7)
      ..cubicTo(75.2, 152, 68, 147.8, 68, 141)
      ..close();
  }

  double _segment(double t, double start, double end, [Curve curve = Curves.linear]) {
    if (t <= start) return 0.0;
    if (t >= end) return 1.0;
    return curve.transform((t - start) / (end - start));
  }

  double _lerpKeyframes(double t, List<double> stops, List<double> values, [Curve curve = Curves.linear]) {
    if (t <= stops.first) return values.first;
    if (t >= stops.last) return values.last;
    for (var i = 0; i < stops.length - 1; i++) {
      if (t <= stops[i + 1]) {
        final localT = (t - stops[i]) / (stops[i + 1] - stops[i]);
        return lerpDouble(values[i], values[i + 1], curve.transform(localT))!;
      }
    }
    return values.last;
  }

  void _drawGlowingStroke(
    Canvas canvas,
    Path path,
    double progress,
    double opacity,
    Shader shader,
    double strokeWidth,
  ) {
    if (progress <= 0 || opacity <= 0) return;
    final extracted = Path();
    for (final metric in path.computeMetrics()) {
      extracted.addPath(metric.extractPath(0, metric.length * progress), Offset.zero);
    }

    // Laser glow pass
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth + 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = shader
      ..color = Colors.white.withValues(alpha: opacity * 0.55)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0);
    canvas.drawPath(extracted, glowPaint);

    // Crisp stroke pass
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = shader
      ..color = Colors.white.withValues(alpha: opacity);
    canvas.drawPath(extracted, strokePaint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    canvas.save();
    canvas.scale(size.width / 512.0, size.height / 512.0);

    const containerRect = Rect.fromLTWH(24, 24, 464, 464);
    final containerRRect = RRect.fromRectAndRadius(containerRect, const Radius.circular(108));

    // 1. Drop shadow + dark squircle container
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.6)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24);
    canvas.drawRRect(containerRRect.shift(const Offset(0, 16)), shadowPaint);

    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF191919), Color(0xFF0E0E0E)],
      ).createShader(containerRect);
    canvas.drawRRect(containerRRect, bgPaint);

    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = const Color(0xFF252422);
    canvas.drawRRect(containerRRect, borderPaint);

    // 2. Ambient backlight bloom
    final auraOpacity = _lerpKeyframes(
      t,
      const [0.0, 0.20, 0.55, 0.85, 0.95, 1.0],
      const [0.2, 0.2, 1.0, 1.0, 0.2, 0.2],
      _easeInOut,
    );
    final auraScale = _lerpKeyframes(
      t,
      const [0.0, 0.20, 0.55, 0.85, 0.95, 1.0],
      const [0.9, 0.9, 1.08, 1.08, 0.9, 0.9],
      _easeInOut,
    );
    canvas.save();
    canvas.clipRRect(containerRRect);
    canvas.translate(256, 256);
    canvas.scale(auraScale);
    canvas.translate(-256, -256);
    final auraPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.0, -0.1),
        radius: 0.65,
        colors: [
          const Color(0xFFF5A623).withValues(alpha: 0.30 * auraOpacity),
          const Color(0xFFF5A623).withValues(alpha: 0.08 * auraOpacity),
          const Color(0xFF141414).withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.60, 1.0],
      ).createShader(containerRect);
    canvas.drawRRect(containerRRect, auraPaint);
    canvas.restore();

    // 3. Squircle border stroke draw
    final squircleProgress = _segment(t, 0.0, 0.45, _easeDraw);
    final squircleOpacity = _lerpKeyframes(
      t,
      const [0.0, 0.10, 0.85, 0.95, 1.0],
      const [0.0, 1.0, 1.0, 0.35, 0.35],
    );
    if (squircleProgress > 0 && squircleOpacity > 0) {
      final squirclePath = Path()..addRRect(containerRRect);
      final drawnSquircle = Path();
      for (final metric in squirclePath.computeMetrics()) {
        drawnSquircle.addPath(
          metric.extractPath(0, metric.length * squircleProgress),
          Offset.zero,
        );
      }
      final squircleStrokePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFF5A623).withValues(alpha: 0.4 * squircleOpacity);
      canvas.drawPath(drawnSquircle, squircleStrokePaint);
    }

    // 4. Centered double overlapping play chevrons (translate 156, 138)
    canvas.save();
    canvas.translate(156, 138);

    // Base chevron fill bloom
    final baseFillOpacity = _lerpKeyframes(
      t,
      const [0.0, 0.35, 0.52, 0.85, 0.95, 1.0],
      const [0.0, 0.0, 1.0, 1.0, 0.0, 0.0],
      _easeInOut,
    );
    final baseFillScale = _lerpKeyframes(
      t,
      const [0.0, 0.35, 0.52, 0.85, 0.95, 1.0],
      const [0.97, 0.97, 1.0, 1.0, 0.97, 0.97],
      _easeInOut,
    );
    if (baseFillOpacity > 0) {
      canvas.save();
      canvas.translate(66, 75);
      canvas.scale(baseFillScale);
      canvas.translate(-66, -75);
      final baseFillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFC68B19).withValues(alpha: baseFillOpacity),
            const Color(0xFF805005).withValues(alpha: baseFillOpacity),
          ],
        ).createShader(const Rect.fromLTWH(0, 0, 140, 152));
      canvas.drawPath(_baseChevronPath, baseFillPaint);
      canvas.restore();
    }

    // Base chevron stroke draw
    final baseStrokeProgress = _segment(t, 0.12, 0.45, _easeDraw);
    final baseStrokeOpacity = _lerpKeyframes(
      t,
      const [0.0, 0.12, 0.15, 0.85, 0.95, 1.0],
      const [0.0, 0.0, 1.0, 1.0, 0.8, 0.8],
    );
    _drawGlowingStroke(
      canvas,
      _baseChevronPath,
      baseStrokeProgress,
      baseStrokeOpacity,
      LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          const Color(0xFFF7B733).withValues(alpha: baseStrokeOpacity),
          const Color(0xFFBA7B10).withValues(alpha: baseStrokeOpacity),
        ],
      ).createShader(const Rect.fromLTWH(0, 0, 140, 152)),
      3.0,
    );

    // Lead chevron fill bloom + specular rim
    final leadFillOpacity = _lerpKeyframes(
      t,
      const [0.0, 0.42, 0.60, 0.85, 0.95, 1.0],
      const [0.0, 0.0, 1.0, 1.0, 0.0, 0.0],
      _easeInOut,
    );
    final leadFillScale = _lerpKeyframes(
      t,
      const [0.0, 0.42, 0.60, 0.85, 0.95, 1.0],
      const [0.97, 0.97, 1.0, 1.0, 0.97, 0.97],
      _easeInOut,
    );
    if (leadFillOpacity > 0) {
      canvas.save();
      canvas.translate(134, 75);
      canvas.scale(leadFillScale);
      canvas.translate(-134, -75);
      final leadFillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFFFDE8A).withValues(alpha: leadFillOpacity),
            const Color(0xFFF7B733).withValues(alpha: leadFillOpacity),
            const Color(0xFFE08E0B).withValues(alpha: leadFillOpacity),
          ],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(const Rect.fromLTWH(68, 0, 140, 152));
      canvas.drawPath(_leadChevronPath, leadFillPaint);

      final rimPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = const Color(0xFFFFF8E0).withValues(alpha: 0.65 * leadFillOpacity);
      canvas.drawPath(_leadChevronPath, rimPaint);
      canvas.restore();
    }

    // Lead chevron stroke draw
    final leadStrokeProgress = _segment(t, 0.20, 0.55, _easeDraw);
    final leadStrokeOpacity = _lerpKeyframes(
      t,
      const [0.0, 0.20, 0.24, 0.85, 0.95, 1.0],
      const [0.0, 0.0, 1.0, 1.0, 0.8, 0.8],
    );
    _drawGlowingStroke(
      canvas,
      _leadChevronPath,
      leadStrokeProgress,
      leadStrokeOpacity,
      LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: leadStrokeOpacity),
          const Color(0xFFFFE699).withValues(alpha: leadStrokeOpacity),
          const Color(0xFFE5A93B).withValues(alpha: leadStrokeOpacity),
        ],
        stops: const [0.0, 0.4, 1.0],
      ).createShader(const Rect.fromLTWH(68, 0, 140, 152)),
      3.5,
    );

    // Spark tracking front chevron
    final sparkOpacity = _lerpKeyframes(
      t,
      const [0.0, 0.20, 0.22, 0.55, 0.60, 1.0],
      const [0.0, 0.0, 1.0, 1.0, 0.0, 0.0],
    );
    if (sparkOpacity > 0) {
      final sparkX = _lerpKeyframes(
        t,
        const [0.0, 0.22, 0.35, 0.48, 0.55, 1.0],
        const [68.0, 68.0, 200.0, 68.0, 68.0, 68.0],
        _easeDraw,
      );
      final sparkY = _lerpKeyframes(
        t,
        const [0.0, 0.22, 0.35, 0.48, 0.55, 1.0],
        const [10.0, 10.0, 75.0, 141.0, 10.0, 10.0],
        _easeDraw,
      );
      final sparkScale = _lerpKeyframes(
        t,
        const [0.0, 0.20, 0.22, 0.35, 0.48, 0.55, 0.60, 1.0],
        const [0.0, 0.0, 1.0, 1.3, 1.0, 0.8, 0.0, 0.0],
        _easeDraw,
      );
      final sparkCenter = Offset(sparkX, sparkY);
      final sparkGlow = Paint()
        ..color = Colors.white.withValues(alpha: sparkOpacity * 0.8)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5);
      canvas.drawCircle(sparkCenter, 4.5 * sparkScale, sparkGlow);

      final sparkCore = Paint()
        ..color = Colors.white.withValues(alpha: sparkOpacity);
      canvas.drawCircle(sparkCenter, 4.5 * sparkScale, sparkCore);
    }

    canvas.restore(); // End chevrons group

    // 5. Watchy wordmark reveal
    final wordmarkOpacity = _lerpKeyframes(
      t,
      const [0.0, 0.35, 0.38, 0.65, 0.85, 0.95, 1.0],
      const [0.0, 0.0, 1.0, 1.0, 1.0, 0.0, 0.0],
    );
    final wordmarkReveal = _segment(t, 0.35, 0.65, _easeDraw);
    if (wordmarkOpacity > 0 && wordmarkReveal > 0) {
      final textPainter = TextPainter(
        text: TextSpan(
          children: [
            TextSpan(text: 'watch', style: watchStyle),
            TextSpan(text: 'y', style: yStyle),
          ],
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout();

      final textLeft = 256.0 - textPainter.width / 2.0;
      final textTop = 386.0 - textPainter.height * 0.78;
      final textRect = Rect.fromLTWH(
        textLeft - 8,
        textTop - 8,
        (textPainter.width + 16) * wordmarkReveal,
        textPainter.height + 16,
      );

      canvas.save();
      canvas.clipRect(textRect);
      canvas.saveLayer(
        Rect.fromLTWH(textLeft - 8, textTop - 8, textPainter.width + 16, textPainter.height + 16),
        Paint()..color = Colors.white.withValues(alpha: wordmarkOpacity),
      );
      textPainter.paint(canvas, Offset(textLeft, textTop));
      canvas.restore();
      canvas.restore();
    }

    canvas.restore(); // End 512x512 scale
  }

  @override
  bool shouldRepaint(covariant _WatchyLogoPainter oldDelegate) => false;
}
