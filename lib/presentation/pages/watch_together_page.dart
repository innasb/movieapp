import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../core/theme/app_theme.dart';
import '../../data/datasources/room_remote_data_source.dart';
import '../../data/datasources/chat_remote_data_source.dart';
import '../cubits/watch_room_cubit.dart';
import '../cubits/watch_room_state.dart';

class WatchTogetherPage extends StatefulWidget {
  final int contentId;
  final String contentType;
  final int? season;
  final int? episode;
  final String? subOrDub;
  final String? contentTitle;

  const WatchTogetherPage({
    super.key,
    required this.contentId,
    required this.contentType,
    this.season,
    this.episode,
    this.subOrDub,
    this.contentTitle,
  });

  @override
  State<WatchTogetherPage> createState() => _WatchTogetherPageState();
}

class _WatchTogetherPageState extends State<WatchTogetherPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseCtrl;
  late Animation<double> _pulseAnim;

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
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => WatchRoomCubit(
        roomDataSource: RoomRemoteDataSource(),
        chatDataSource: ChatRemoteDataSource(),
      ),
      child: BlocConsumer<WatchRoomCubit, WatchRoomState>(
        listener: (ctx, state) {
          if (state is WatchRoomCreated || state is WatchRoomActive) {
            final room = state is WatchRoomCreated
                ? state.room
                : (state as WatchRoomActive).room;
            ctx.pushReplacement('/room/${room.roomId}');
          } else if (state is WatchRoomError) {
            ScaffoldMessenger.of(ctx).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: AppTheme.accent(ctx),
              ),
            );
          }
        },
        builder: (ctx, state) {
          final isDark = AppTheme.isDark(ctx);
          final textPrimary = AppTheme.textPrimary(ctx);
          final accent = AppTheme.accent(ctx);

          return Scaffold(
            appBar: AppBar(
              title: Text(
                'create_room'.tr(),
                style: AppTheme.font(
                  color: textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            body: state is WatchRoomLoading
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: accent),
                        const SizedBox(height: 20),
                        Text(
                          state.message,
                          style: AppTheme.font(
                            color: textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  )
                : _body(ctx, isDark, textPrimary),
          );
        },
      ),
    );
  }

  Widget _body(BuildContext ctx, bool isDark, Color textPrimary) {
    final accent = AppTheme.accent(ctx);
    final textSecondary = AppTheme.textSecondary(ctx);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : AppTheme.lightOutlineVariant;
    final cardBg = isDark ? AppTheme.surfaceDark : const Color(0xFFFAF7F0);
    final innerBg = isDark
        ? Colors.white.withValues(alpha: 0.05)
        : const Color(0xFFF3EFE6);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Pulsing icon
              Center(
                child: AnimatedBuilder(
                  animation: _pulseAnim,
                  builder: (_, _) => Transform.scale(
                    scale: _pulseAnim.value,
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isDark
                              ? [AppTheme.goldLight, AppTheme.gold]
                              : [const Color(0xFFC98C1A), accent],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: accent.withValues(alpha: 0.35),
                            blurRadius: 20,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.people_alt_rounded,
                        color: AppTheme.onAccent(ctx),
                        size: 38,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'watch_together'.tr(),
                textAlign: TextAlign.center,
                style: AppTheme.font(
                  color: textPrimary,
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'watch_together_desc'.tr(),
                textAlign: TextAlign.center,
                style: AppTheme.font(color: textSecondary, fontSize: 14),
              ),
              const SizedBox(height: 32),

              // --- Create Room Card ---
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: borderColor),
                      boxShadow: [
                        BoxShadow(
                          color: isDark
                              ? Colors.black.withValues(alpha: 0.35)
                              : const Color(0xFF281800).withValues(alpha: 0.06),
                          blurRadius: 20,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: innerBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      Icons.add_circle_outline,
                                      color: accent,
                                      size: 24,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'create_room'.tr(),
                                          style: AppTheme.font(
                                            color: textPrimary,
                                            fontSize: 18,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'create_room_desc'.tr(),
                                          style: AppTheme.font(
                                            color: textSecondary,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (widget.contentTitle != null &&
                                  widget.contentTitle!.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                Divider(color: borderColor, height: 1),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.movie_outlined,
                                      size: 16,
                                      color: accent,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        widget.contentTitle!.toUpperCase(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTheme.font(
                                          color: textPrimary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 1.0,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          height: 54,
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
                                color: accent.withValues(alpha: 0.32),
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
                              onTap: () =>
                                  ctx.read<WatchRoomCubit>().createRoom(
                                    contentId: widget.contentId,
                                    contentType: widget.contentType,
                                    season: widget.season,
                                    episode: widget.episode,
                                    subOrDub: widget.subOrDub,
                                  ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.play_circle_filled,
                                    size: 20,
                                    color: AppTheme.onAccent(ctx),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    'create_and_share'.tr().toUpperCase(),
                                    style: AppTheme.font(
                                      color: AppTheme.onAccent(ctx),
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Info
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: accent.withValues(alpha: 0.22)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: accent, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'watch_together_info'.tr(),
                        style: AppTheme.font(
                          color: textSecondary,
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
