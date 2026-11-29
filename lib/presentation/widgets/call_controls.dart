import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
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
              color: const Color(0xFF1C1C1C).withOpacity(0.96),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: Colors.green.withOpacity(0.6),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.55),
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
                    color: Colors.green.withOpacity(0.18),
                  ),
                  child: Icon(
                    isVideo ? Icons.videocam : Icons.call,
                    color: Colors.greenAccent,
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
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isVideo
                            ? 'Incoming video call...'
                            : 'Incoming voice call...',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _ctrlBtn(
                  icon: Icons.call_end,
                  color: Colors.white,
                  bgColor: Colors.red,
                  onTap: cubit.rejectCall,
                ),
                const SizedBox(width: 10),
                _ctrlBtn(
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
              border: Border.all(color: const Color(0xFFE50914), width: 2),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 12),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1C).withOpacity(0.9),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (state.status == CallStatus.calling)
            const Padding(
              padding: EdgeInsets.only(right: 10),
              child: Text(
                'Calling...',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else if (state.status == CallStatus.connecting)
            const Padding(
              padding: EdgeInsets.only(right: 10),
              child: Text(
                'Connecting...',
                style: TextStyle(
                  color: Colors.amberAccent,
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
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          _ctrlBtn(
            icon: state.isMuted ? Icons.mic_off : Icons.mic,
            color: state.isMuted ? Colors.red : Colors.white70,
            onTap: cubit.toggleMute,
          ),
          const SizedBox(width: 8),
          if (!kIsWeb) ...[
            _ctrlBtn(
              icon: state.isSpeakerOn ? Icons.volume_up : Icons.hearing,
              color: state.isSpeakerOn ? Colors.white70 : Colors.amberAccent,
              onTap: cubit.toggleSpeaker,
            ),
            const SizedBox(width: 8),
          ],
          if (state.callType == CallType.video) ...[
            _ctrlBtn(
              icon: state.isCameraOn ? Icons.videocam : Icons.videocam_off,
              color: state.isCameraOn ? Colors.white70 : Colors.red,
              onTap: cubit.toggleCamera,
            ),
            const SizedBox(width: 8),
          ],
          _ctrlBtn(
            icon: Icons.call_end,
            color: Colors.white,
            bgColor: Colors.red,
            onTap: cubit.endCall,
          ),
        ],
      ),
    );
  }

  Widget _ctrlBtn({
    required IconData icon,
    required Color color,
    Color? bgColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: bgColor ?? Colors.white.withOpacity(0.1),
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
