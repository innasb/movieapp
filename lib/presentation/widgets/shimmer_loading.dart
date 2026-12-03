import 'package:flutter/material.dart';

/// Animated shimmer placeholder box using a sweeping linear gradient.
class ShimmerBox extends StatefulWidget {
  final double? width;
  final double? height;
  final double borderRadius;

  const ShimmerBox({
    super.key,
    this.width,
    this.height,
    this.borderRadius = 12,
  });

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark ? const Color(0xFF242424) : const Color(0xFFE5E2DC);
    final highlightColor =
        isDark ? const Color(0xFF3A3A3A) : const Color(0xFFF6F3ED);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final slide = _controller.value * 2 - 1;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              begin: Alignment(-1.0 + slide, -0.3),
              end: Alignment(1.0 + slide, 0.3),
              colors: [baseColor, highlightColor, baseColor],
              stops: const [0.1, 0.5, 0.9],
            ),
          ),
        );
      },
    );
  }
}

/// Shimmer skeleton matching the Home / TV Shows feed layout.
class HomeShimmerLoading extends StatelessWidget {
  final bool showChips;

  const HomeShimmerLoading({super.key, this.showChips = true});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final height = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : MediaQuery.sizeOf(context).height;

        final chipCount = (width / 88).ceil().clamp(5, 20);
        final cardCount = (width / 152).ceil().clamp(4, 16);
        final sectionCount = ((height - (showChips ? 80 : 16)) / 290)
            .ceil()
            .clamp(2, 5);

        return SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showChips) ...[
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: chipCount,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, index) => ShimmerBox(
                      width: index == 0 ? 96 : 76,
                      height: 36,
                      borderRadius: 18,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
              for (var s = 0; s < sectionCount; s++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ShimmerBox(
                    width: s.isEven ? 140 : 120,
                    height: 22,
                    borderRadius: 6,
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 240,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: cardCount,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, index) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const ShimmerBox(
                          width: 140,
                          height: 196,
                          borderRadius: 16,
                        ),
                        const SizedBox(height: 8),
                        ShimmerBox(
                          width: index.isEven ? 110 : 95,
                          height: 14,
                          borderRadius: 4,
                        ),
                      ],
                    ),
                  ),
                ),
                if (s < sectionCount - 1) const SizedBox(height: 24),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Shimmer skeleton matching the Movie / TV Show detail page content below the backdrop.
class DetailShimmerLoading extends StatelessWidget {
  final bool includeBackdrop;

  const DetailShimmerLoading({super.key, this.includeBackdrop = false});

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ShimmerBox(width: 240, height: 30, borderRadius: 8),
          const SizedBox(height: 14),
          Row(
            children: const [
              ShimmerBox(width: 48, height: 16, borderRadius: 4),
              SizedBox(width: 16),
              ShimmerBox(width: 54, height: 20, borderRadius: 4),
              SizedBox(width: 16),
              ShimmerBox(width: 48, height: 16, borderRadius: 4),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: const [
              Expanded(
                child: ShimmerBox(height: 54, borderRadius: 27),
              ),
              SizedBox(width: 12),
              ShimmerBox(width: 54, height: 54, borderRadius: 27),
              SizedBox(width: 12),
              ShimmerBox(width: 54, height: 54, borderRadius: 27),
            ],
          ),
          const SizedBox(height: 32),
          const ShimmerBox(width: 110, height: 22, borderRadius: 6),
          const SizedBox(height: 14),
          const ShimmerBox(width: double.infinity, height: 14, borderRadius: 4),
          const SizedBox(height: 8),
          const ShimmerBox(width: double.infinity, height: 14, borderRadius: 4),
          const SizedBox(height: 8),
          const ShimmerBox(width: double.infinity, height: 14, borderRadius: 4),
          const SizedBox(height: 8),
          const ShimmerBox(width: 200, height: 14, borderRadius: 4),
          const SizedBox(height: 24),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: const [
              ShimmerBox(width: 84, height: 34, borderRadius: 20),
              ShimmerBox(width: 96, height: 34, borderRadius: 20),
              ShimmerBox(width: 76, height: 34, borderRadius: 20),
            ],
          ),
        ],
      ),
    );

    if (!includeBackdrop) return content;

    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ShimmerBox(
            width: double.infinity,
            height: MediaQuery.sizeOf(context).height * 0.5,
            borderRadius: 0,
          ),
          content,
        ],
      ),
    );
  }
}
