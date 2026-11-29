import 'package:equatable/equatable.dart';

enum CallStatus { idle, calling, ringing, connecting, connected, ended }
enum CallType { voice, video }

class CallState extends Equatable {
  final CallStatus status;
  final CallType callType;
  final String? callId;
  final String? callerUid;
  final String? callerName;
  final bool isMuted;
  final bool isCameraOn;
  final bool isSpeakerOn;
  final Duration callDuration;
  final String? error;

  const CallState({
    this.status = CallStatus.idle,
    this.callType = CallType.voice,
    this.callId,
    this.callerUid,
    this.callerName,
    this.isMuted = false,
    this.isCameraOn = false,
    this.isSpeakerOn = true,
    this.callDuration = Duration.zero,
    this.error,
  });

  CallState copyWith({
    CallStatus? status,
    CallType? callType,
    String? callId,
    String? callerUid,
    String? callerName,
    bool? isMuted,
    bool? isCameraOn,
    bool? isSpeakerOn,
    Duration? callDuration,
    String? error,
  }) {
    return CallState(
      status: status ?? this.status,
      callType: callType ?? this.callType,
      callId: callId ?? this.callId,
      callerUid: callerUid ?? this.callerUid,
      callerName: callerName ?? this.callerName,
      isMuted: isMuted ?? this.isMuted,
      isCameraOn: isCameraOn ?? this.isCameraOn,
      isSpeakerOn: isSpeakerOn ?? this.isSpeakerOn,
      callDuration: callDuration ?? this.callDuration,
      error: error,
    );
  }

  bool get isActive =>
      status == CallStatus.connected ||
      status == CallStatus.connecting ||
      status == CallStatus.calling ||
      status == CallStatus.ringing;

  @override
  List<Object?> get props => [
        status,
        callType,
        callId,
        callerUid,
        callerName,
        isMuted,
        isCameraOn,
        isSpeakerOn,
        callDuration,
        error,
      ];
}
