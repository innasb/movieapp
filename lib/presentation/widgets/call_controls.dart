import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import '../../core/theme/app_theme.dart';
import '../cubits/call_cubit.dart';
import '../cubits/call_state.dart';

/// Floating call controls, incoming-call prompt, and video overlay for Watch Together.
class CallControls extends StatelessWidget {
  final String roomId;
  const CallControls({super.key, required this.roomId});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CallCubit, CallState>(
      builder: (ctx, state) {
        if (!state.isActive) return const SizedBox.shrink();

        final cubit = ctx.read<CallCubit>();

        if (state.status == CallStatus.ringing) {
          return _incomingCallCard(ctx, state, cubit);
        }

        final showVideoPreview = state.callType == CallType.video ||
            (state.status == CallStatus.connected &&
                cubit.remoteRenderer.renderVideo);

        return Positioned(
          top: 60,
          right: 16,
          child: PointerInterceptor(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Keep a 1x1 RTCVideoView mounted for voice-only calls on Web so
                // the browser plays the remote audio track.
                if ((state.status == CallStatus.connecting ||
                        state.status == CallStatus.connected) &&
                    !showVideoPreview)
                  SizedBox(
                    width: 1,
                    height: 1,
                    child: RTCVideoView(cubit.remoteRenderer),
                  ),
                if (showVideoPreview) _videoPreview(ctx, state),
                const SizedBox(height: 8),
                _controlPill(ctx, state),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _incomingCallCard(
    BuildContext ctx,
    CallState state,
    CallCubit cubit,
  ) {
    final isVideo = state.callType == CallType.video;
    final caller = state.callerName ?? 'Someone';
    final isDark = AppTheme.isDark(ctx);
    final textPrimary = AppTheme.textPrimary(ctx);
    final textSecondary = AppTheme.textSecondary(ctx);
    final cardBg = isDark
        ? const Color(0xFF1C1C1C).withValues(alpha: 0.96)
        : const Color(0xFFFAF7F0).withValues(alpha: 0.97);

    return Positioned(
      top: 64,
      left: 16,
      right: 16,
      child: Center(
        child: PointerInterceptor(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 420),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: Colors.green.withValues(alpha: 0.6),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.14),
                  blurRadius: 18,
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.green.withValues(alpha: 0.18),
                  ),
                  child: Icon(
                    isVideo ? Icons.videocam : Icons.call,
                    color: isDark ? Colors.greenAccent : Colors.green[700],
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        caller,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.font(
                          color: textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isVideo
                            ? 'Incoming video call...'
                            : 'Incoming voice call...',
                        style: AppTheme.font(
                          color: textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _ctrlBtn(
                  ctx,
                  icon: Icons.call_end,
                  color: Colors.white,
                  bgColor: Colors.red,
                  onTap: cubit.rejectCall,
                ),
                const SizedBox(width: 10),
                _ctrlBtn(
                  ctx,
                  icon: isVideo ? Icons.videocam : Icons.call,
                  color: Colors.white,
                  bgColor: Colors.green,
                  onTap: cubit.acceptCall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _videoPreview(BuildContext ctx, CallState state) {
    final cubit = ctx.read<CallCubit>();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (state.status == CallStatus.connected &&
            cubit.remoteRenderer.renderVideo)
          Container(
            width: 120,
            height: 160,
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.green, width: 2),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 12),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: RTCVideoView(
                cubit.remoteRenderer,
                objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
              ),
            ),
          ),
        if (state.isCameraOn)
          Container(
            width: 120,
            height: 160,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.accent(ctx), width: 2),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 12),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: RTCVideoView(
                cubit.localRenderer,
                mirror: true,
                objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
              ),
            ),
          ),
      ],
    );
  }

  Widget _controlPill(BuildContext ctx, CallState state) {
    final cubit = ctx.read<CallCubit>();
    final isDark = AppTheme.isDark(ctx);
    final accent = AppTheme.accent(ctx);
    final textPrimary = AppTheme.textPrimary(ctx);
    final textSecondary = AppTheme.textSecondary(ctx);
    final pillBg = isDark
        ? const Color(0xFF1C1C1C).withValues(alpha: 0.92)
        : const Color(0xFFFAF7F0).withValues(alpha: 0.96);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: pillBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.border(ctx)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (state.status == CallStatus.calling)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text(
                'Calling...',
                style: AppTheme.font(
                  color: textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else if (state.status == CallStatus.connecting)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text(
                'Connecting...',
                style: AppTheme.font(
                  color: accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else if (state.status == CallStatus.connected)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text(
                _formatDuration(state.callDuration),
                style: AppTheme.font(
                  color: textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          _ctrlBtn(
            ctx,
            icon: state.isMuted ? Icons.mic_off : Icons.mic,
            color: state.isMuted ? Colors.red : textPrimary,
            onTap: cubit.toggleMute,
          ),
          const SizedBox(width: 8),
          if (!kIsWeb) ...[
            _ctrlBtn(
              ctx,
              icon: state.isSpeakerOn ? Icons.volume_up : Icons.hearing,
              color: state.isSpeakerOn ? textPrimary : accent,
              onTap: cubit.toggleSpeaker,
            ),
            const SizedBox(width: 8),
          ],
          if (state.callType == CallType.video) ...[
            _ctrlBtn(
              ctx,
              icon: state.isCameraOn ? Icons.videocam : Icons.videocam_off,
              color: state.isCameraOn ? textPrimary : Colors.red,
              onTap: cubit.toggleCamera,
            ),
            const SizedBox(width: 8),
          ],
          _ctrlBtn(
            ctx,
            icon: Icons.call_end,
            color: Colors.white,
            bgColor: Colors.red,
            onTap: cubit.endCall,
          ),
        ],
      ),
    );
  }

  Widget _ctrlBtn(
    BuildContext ctx, {
    required IconData icon,
    required Color color,
    Color? bgColor,
    required VoidCallback onTap,
  }) {
    final isDark = AppTheme.isDark(ctx);
    final defaultBg = isDark
        ? Colors.white.withValues(alpha: 0.1)
        : AppTheme.lightSurfaceContainer;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: bgColor ?? defaultBg,
        ),
        child: Icon(icon, color: color, size: 18),
      ),
    );
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
