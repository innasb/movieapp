import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../core/theme/app_theme.dart';
import '../../injection_container.dart' as di;
import '../cubits/watch_room_cubit.dart';
import '../cubits/watch_room_state.dart';

class RoomsPage extends StatefulWidget {
  const RoomsPage({super.key});

  @override
  State<RoomsPage> createState() => _RoomsPageState();
}

class _RoomsPageState extends State<RoomsPage>
    with SingleTickerProviderStateMixin {
  final _codeController = TextEditingController();
  final _ticketKey = GlobalKey<_TicketJoinCardState>();
  late final AnimationController _pulseCtrl;
  late final Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(
      begin: 0.9,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _codeController.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  void _submitJoin(BuildContext ctx) {
    final code = _codeController.text.trim();
    if (code.length == 6) {
      FocusScope.of(ctx).unfocus();
      ctx.read<WatchRoomCubit>().joinRoom(code);
    } else {
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(
          content: Text('enter_valid_code'.tr()),
          backgroundColor: AppTheme.accent(ctx),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => di.sl<WatchRoomCubit>(),
      child: BlocConsumer<WatchRoomCubit, WatchRoomState>(
        listener: (ctx, state) async {
          if (state is WatchRoomActive) {
            await _ticketKey.currentState?.playTearAnimation();
            if (!ctx.mounted) return;
            _codeController.clear();
            ctx.push('/room/${state.room.roomId}');
          } else if (state is WatchRoomError) {
            _ticketKey.currentState?.triggerError();
            ScaffoldMessenger.of(ctx).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.redAccent,
              ),
            );
          }
        },
        builder: (ctx, state) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final textColor =
              Theme.of(ctx).textTheme.bodyLarge?.color ?? Colors.white;

          return Scaffold(
            appBar: AppBar(title: Text('rooms'.tr())),
            body: _body(
              ctx,
              isDark,
              textColor,
              isLoading: state is WatchRoomLoading,
            ),
          );
        },
      ),
    );
  }

  Widget _body(
    BuildContext ctx,
    bool isDark,
    Color textColor, {
    bool isLoading = false,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AnimatedBuilder(
                animation: _pulseAnim,
                builder: (_, __) => Transform.scale(
                  scale: _pulseAnim.value,
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xFFD4A843), Color(0xFFFF6B35)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFD4A843).withOpacity(0.4),
                          blurRadius: 20,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.people_alt_rounded,
                      color: Colors.white,
                      size: 40,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'join_room'.tr(),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: textColor,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'join_room_desc'.tr(),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: textColor.withOpacity(0.6),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 32),
              _TicketJoinCard(
                key: _ticketKey,
                isDark: isDark,
                isLoading: isLoading,
                controller: _codeController,
                onValidated: () => _submitJoin(ctx),
                onInvalid: () => _submitJoin(ctx),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.amber.withOpacity(0.2)),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Colors.amber[600],
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'watch_together_info'.tr(),
                        style: TextStyle(
                          color: textColor.withOpacity(0.7),
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TicketJoinCard extends StatefulWidget {
  final bool isDark;
  final bool isLoading;
  final TextEditingController controller;
  final VoidCallback onValidated;
  final VoidCallback onInvalid;

  const _TicketJoinCard({
    super.key,
    required this.isDark,
    this.isLoading = false,
    required this.controller,
    required this.onValidated,
    required this.onInvalid,
  });

  @override
  State<_TicketJoinCard> createState() => _TicketJoinCardState();
}

class _TicketJoinCardState extends State<_TicketJoinCard>
    with TickerProviderStateMixin {
  final FocusNode _focusNode = FocusNode();
  late final AnimationController _tearCtrl;
  late final AnimationController _shakeCtrl;
  bool _isTearing = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _tearCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    );
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    widget.controller.addListener(_onTextChanged);
    _focusNode.addListener(_onFocusChanged);
  }

  void _onTextChanged() {
    if (_hasError) {
      _hasError = false;
    }
    if (mounted) setState(() {});
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    _tearCtrl.dispose();
    _shakeCtrl.dispose();
    super.dispose();
  }

  void triggerError() {
    if (!mounted) return;
    setState(() => _hasError = true);
    _shakeCtrl.forward(from: 0.0);
    _focusNode.requestFocus();
  }

  Future<void> playTearAnimation() async {
    if (!mounted || _isTearing) return;
    _focusNode.unfocus();
    setState(() {
      _hasError = false;
      _isTearing = true;
    });
    await _tearCtrl.forward(from: 0.0);
    if (mounted) {
      _tearCtrl.reset();
      setState(() => _isTearing = false);
    }
  }

  void _handleValidateTap() {
    if (_isTearing || widget.isLoading) return;
    final code = widget.controller.text.trim();
    if (code.length != 6) {
      triggerError();
      widget.onInvalid();
      return;
    }

    _focusNode.unfocus();
    widget.onValidated();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final ticketBg = isDark ? AppTheme.surfaceDark : const Color(0xFFFAF7F0);
    final innerBg = isDark
        ? Colors.white.withOpacity(0.05)
        : const Color(0xFFF3EFE6);
    final boxBg = isDark
        ? Colors.white.withOpacity(0.07)
        : const Color(0xFFF0EBE0);
    final stubBg = isDark ? const Color(0xFF121214) : const Color(0xFFF1ECE1);
    final borderColor = isDark
        ? Colors.white.withOpacity(0.12)
        : AppTheme.lightOutlineVariant;
    final canvasBg = AppTheme.canvas(context);
    final textPrimary = AppTheme.textPrimary(context);
    final textSecondary = AppTheme.textSecondary(context);
    final accent = AppTheme.accent(context);

    final code = widget.controller.text;

    return AnimatedBuilder(
      animation: _tearCtrl,
      builder: (context, _) {
        final t = _tearCtrl.value;
        // Phase 1 (0 -> 0.45): tear sweeps across perforation
        final sweepProgress = (t / 0.45).clamp(0.0, 1.0);
        // Phase 2 (0.30 -> 1.0): bottom stub detaches, tilts, drops, and fades
        final detachProgress = ((t - 0.30) / 0.70).clamp(0.0, 1.0);
        final curvedDetach = Curves.easeInCubic.transform(detachProgress);

        final stubDy = curvedDetach * 56.0;
        final stubAngle = curvedDetach * 0.09;
        final stubOpacity = (1.0 - curvedDetach).clamp(0.0, 1.0);
        final topLift = Curves.easeOut.transform(sweepProgress) * -3.0;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Top Ticket Body ──
            Transform.translate(
              offset: Offset(0, topLift),
              child: Container(
                decoration: BoxDecoration(
                  color: ticketBg,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                  border: Border(
                    top: BorderSide(color: borderColor),
                    left: BorderSide(color: borderColor),
                    right: BorderSide(color: borderColor),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isDark
                          ? Colors.black.withOpacity(0.35)
                          : const Color(0xFF281800).withOpacity(0.06),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
                  decoration: BoxDecoration(
                    color: innerBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'PASSCODE',
                            style: AppTheme.font(
                              color: textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.5,
                            ),
                          ),
                          Text(
                            '6 CHARACTERS',
                            style: AppTheme.font(
                              color: _hasError ? Colors.redAccent : accent,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      // 6 Character Boxes backed by hidden TextField
                      GestureDetector(
                        onTap: () => _focusNode.requestFocus(),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // Visual 6-box row with shake + red error reaction
                            AnimatedBuilder(
                              animation: _shakeCtrl,
                              builder: (context, child) {
                                final dx =
                                    math.sin(_shakeCtrl.value * math.pi * 4) *
                                    9.0 *
                                    (1.0 - _shakeCtrl.value);
                                return Transform.translate(
                                  offset: Offset(dx, 0),
                                  child: child,
                                );
                              },
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: List.generate(6, (index) {
                                  final char = index < code.length
                                      ? code[index]
                                      : '';
                                  final isActiveSlot =
                                      _focusNode.hasFocus &&
                                      (index == code.length ||
                                          (code.length == 6 && index == 5));
                                  final slotColor = _hasError
                                      ? Colors.redAccent.withOpacity(0.10)
                                      : boxBg;
                                  final slotBorderColor = _hasError
                                      ? Colors.redAccent
                                      : (isActiveSlot ? accent : borderColor);
                                  final slotBorderWidth =
                                      (_hasError || isActiveSlot) ? 1.5 : 1.0;

                                  return Expanded(
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 160,
                                      ),
                                      height: 64,
                                      margin: EdgeInsets.only(
                                        right: index < 5 ? 8 : 0,
                                      ),
                                      decoration: BoxDecoration(
                                        color: slotColor,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: slotBorderColor,
                                          width: slotBorderWidth,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: _hasError
                                                ? Colors.redAccent.withOpacity(
                                                    0.22,
                                                  )
                                                : (isDark
                                                      ? Colors.black
                                                            .withOpacity(0.25)
                                                      : const Color(
                                                          0xFF281800,
                                                        ).withOpacity(0.08)),
                                            blurRadius: 5,
                                            offset: const Offset(0, 3),
                                          ),
                                        ],
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        char,
                                        style: AppTheme.font(
                                          color: _hasError
                                              ? Colors.redAccent
                                              : textPrimary,
                                          fontSize: 22,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              ),
                            ),
                            // Invisible TextField capturing keyboard input
                            Opacity(
                              opacity: 0.0,
                              child: TextField(
                                controller: widget.controller,
                                focusNode: _focusNode,
                                maxLength: 6,
                                textCapitalization:
                                    TextCapitalization.characters,
                                textInputAction: TextInputAction.go,
                                onSubmitted: (_) => _handleValidateTap(),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'[A-Za-z0-9]'),
                                  ),
                                  _UpperCaseFmt(),
                                ],
                                decoration: const InputDecoration(
                                  counterText: '',
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ── Perforation Strip with Side Notches ──
            Container(
              width: double.infinity,
              height: 34,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [ticketBg, stubBg],
                ),
                border: Border(
                  left: BorderSide(color: borderColor),
                  right: BorderSide(color: borderColor),
                ),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  // Dashed perforation — from left cutout to pill, and pill to right cutout
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 13.0),
                      child: CustomPaint(
                        painter: _PerforationPainter(
                          dashColor: borderColor,
                          tearColor: accent,
                          tearProgress: sweepProgress,
                        ),
                      ),
                    ),
                  ),
                  // Center perforation pill
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Color.lerp(ticketBg, stubBg, 0.5),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: sweepProgress > 0 ? accent : borderColor,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.content_cut,
                          size: 12,
                          color: sweepProgress > 0 ? accent : textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'PERFORATION • TEAR TO VALIDATE',
                          style: AppTheme.font(
                            color: sweepProgress > 0 ? accent : textSecondary,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Left semicircular cutout
                  Positioned(
                    left: -14,
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: canvasBg,
                        shape: BoxShape.circle,
                        border: Border.all(color: borderColor),
                      ),
                    ),
                  ),
                  // Right semicircular cutout
                  Positioned(
                    right: -14,
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: canvasBg,
                        shape: BoxShape.circle,
                        border: Border.all(color: borderColor),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── Bottom Ticket Stub (Tears & Detaches) ──
            Transform.translate(
              offset: Offset(0, stubDy),
              child: Transform.rotate(
                angle: stubAngle,
                alignment: Alignment.topLeft,
                child: Opacity(
                  opacity: stubOpacity,
                  child: ClipPath(
                    clipper: detachProgress > 0.02 ? _TornStubClipper() : null,
                    child: Container(
                      decoration: BoxDecoration(
                        color: stubBg,
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(20),
                        ),
                        border: Border(
                          bottom: BorderSide(color: borderColor),
                          left: BorderSide(color: borderColor),
                          right: BorderSide(color: borderColor),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: isDark
                                ? Colors.black.withOpacity(0.35)
                                : const Color(0xFF281800).withOpacity(0.06),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                      child: Container(
                        height: 56,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: isDark
                                ? [AppTheme.goldLight, AppTheme.gold]
                                : [const Color(0xFFC98C1A), accent],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withOpacity(0.32),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: _handleValidateTap,
                            child: widget.isLoading
                                ? Center(
                                    child: SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: AppTheme.onAccent(context),
                                      ),
                                    ),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.confirmation_number_outlined,
                                        size: 20,
                                        color: AppTheme.onAccent(context),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        'VALIDATE & ENTER SALON',
                                        style: AppTheme.font(
                                          color: AppTheme.onAccent(context),
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1.6,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Icon(
                                        Icons.arrow_forward,
                                        size: 18,
                                        color: AppTheme.onAccent(context),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PerforationPainter extends CustomPainter {
  final Color dashColor;
  final Color tearColor;
  final double tearProgress;

  _PerforationPainter({
    required this.dashColor,
    required this.tearColor,
    required this.tearProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    const dashWidth = 5.0;
    const dashSpace = 4.0;
    final paint = Paint()
      ..color = dashColor
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    double startX = 0;
    while (startX < size.width) {
      canvas.drawLine(
        Offset(startX, y),
        Offset((startX + dashWidth).clamp(0, size.width), y),
        paint,
      );
      startX += dashWidth + dashSpace;
    }

    if (tearProgress > 0) {
      final tearPaint = Paint()
        ..color = tearColor
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width * tearProgress, y),
        tearPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PerforationPainter oldDelegate) =>
      oldDelegate.tearProgress != tearProgress ||
      oldDelegate.dashColor != dashColor;
}

class _TornStubClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    const toothWidth = 10.0;
    const toothHeight = 4.0;
    path.moveTo(0, toothHeight);
    double x = 0;
    bool up = true;
    while (x < size.width) {
      x += toothWidth;
      path.lineTo(x.clamp(0, size.width), up ? 0 : toothHeight);
      up = !up;
    }
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _UpperCaseFmt extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue nv,
  ) => TextEditingValue(text: nv.text.toUpperCase(), selection: nv.selection);
}
