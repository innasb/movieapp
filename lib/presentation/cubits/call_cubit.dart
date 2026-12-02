import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:uuid/uuid.dart';
import '../../core/services/web_call_notification.dart';
import '../../core/utils/auth_service.dart';
import '../../core/utils/ringtone.dart';
import '../../data/datasources/webrtc_signaling.dart';
import 'call_state.dart';

/// Cubit managing voice/video calls in a Watch Together room.
///
/// State machine:
///   idle -> calling -> connected -> ended -> idle   (caller)
///   idle -> ringing -> connected -> ended -> idle   (callee)
class CallCubit extends Cubit<CallState> {
  static const Duration noAnswerTimeout = Duration(seconds: 30);
  static const Duration iceConnectTimeout = Duration(seconds: 15);

  WebRTCSignaling? _signaling;
  StreamSubscription<CallInvite?>? _inviteSub;
  StreamSubscription<MediaStream>? _remoteStreamSub;
  StreamSubscription<RTCPeerConnectionState>? _connStateSub;
  StreamSubscription<RTCIceConnectionState>? _iceStateSub;
  Timer? _durationTimer;
  Timer? _noAnswerTimer;
  Timer? _connectingTimer;

  String? _roomId;
  bool _isCaller = false;
  bool _isCleaningUp = false;

  final RTCVideoRenderer localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer remoteRenderer = RTCVideoRenderer();
  late final Future<void> _renderersReady;

  CallCubit() : super(const CallState()) {
    _renderersReady = initRenderers();
  }

  /// Initialize video renderers.
  Future<void> initRenderers() async {
    try {
      await localRenderer.initialize();
      await remoteRenderer.initialize();
    } catch (e) {
      debugPrint('[CALL] initRenderers error: $e');
    }
  }

  /// Subscribe to incoming call invites for [roomId] as soon as the user
  /// enters the room.
  Future<void> initForRoom(String roomId) async {
    if (_roomId == roomId && _inviteSub != null) return;
    _roomId = roomId;

    try {
      await AuthService.ensureAuthenticated();
      final uid = AuthService.currentUid;
      debugPrint('[CALL] initForRoom roomId=$roomId uid=$uid');

      await _inviteSub?.cancel();
      await _signaling?.dispose();

      _signaling = WebRTCSignaling(roomId: roomId, localUid: uid);
      _attachPeerListeners(_signaling!);

      _inviteSub = _signaling!.listenToCallInvite().listen(
        _onInviteChanged,
        onError: (e) => debugPrint('[CALL] invite stream error: $e'),
      );
    } catch (e) {
      debugPrint('[CALL] initForRoom error: $e');
    }
  }

  void _attachPeerListeners(WebRTCSignaling sig) {
    _remoteStreamSub?.cancel();
    _remoteStreamSub = sig.onRemoteStream.listen(
      (stream) async {
        debugPrint(
          '[CALL] remote stream attached '
          '(audioTracks=${stream.getAudioTracks().length}, '
          'videoTracks=${stream.getVideoTracks().length})',
        );
        await _renderersReady;
        remoteRenderer.srcObject = stream;
      },
      onError: (e) => debugPrint('[CALL] remoteStream error: $e'),
    );

    _connStateSub?.cancel();
    _connStateSub = sig.onConnectionState.listen(
      (rtcState) {
        if (rtcState == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          _onPeerConnected();
        } else if (rtcState ==
            RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          _onPeerFailed();
        } else if (rtcState ==
            RTCPeerConnectionState.RTCPeerConnectionStateClosed) {
          if (state.isActive) {
            endCall();
          }
        }
      },
      onError: (e) => debugPrint('[CALL] connectionState error: $e'),
    );

    _iceStateSub?.cancel();
    _iceStateSub = sig.onIceConnectionState.listen(
      (iceState) {
        if (iceState == RTCIceConnectionState.RTCIceConnectionStateConnected ||
            iceState == RTCIceConnectionState.RTCIceConnectionStateCompleted) {
          _onPeerConnected();
        } else if (iceState ==
            RTCIceConnectionState.RTCIceConnectionStateFailed) {
          _onPeerFailed();
        }
      },
      onError: (e) => debugPrint('[CALL] iceConnectionState error: $e'),
    );
  }

  void _onPeerConnected() {
    if (isClosed) return;
    _noAnswerTimer?.cancel();
    _connectingTimer?.cancel();
    stopRingtone();
    clearIncomingCallWebNotification();
    if (state.status != CallStatus.connected) {
      debugPrint('[CALL] WebRTC peer connected!');
      emit(state.copyWith(status: CallStatus.connected));
      _startDurationTimer();
    }
  }

  Future<void> _onPeerFailed() async {
    if (isClosed || !state.isActive) return;
    debugPrint('[CALL] WebRTC peer connection failed');
    await _endCallWithError(
      'Could not connect audio/video (NAT/firewall). '
      'If on different networks, configure a TURN server in .env.',
    );
  }

  void _onInviteChanged(CallInvite? invite) {
    if (isClosed) return;
    if (invite == null) return;

    final myUid = AuthService.currentUid;
    debugPrint(
      '[CALL] <- invite snapshot callId=${invite.callId} '
      'status=${invite.status} from=${invite.fromUid} (me=$myUid) '
      'localStatus=${state.status}',
    );

    // Ignore stale invites older than 60s
    if (invite.createdAtMs > 0) {
      final ageMs = DateTime.now().millisecondsSinceEpoch - invite.createdAtMs;
      if (ageMs > 60000 && invite.status == 'ringing') {
        debugPrint('[CALL] ignoring stale ringing invite (age=${ageMs}ms)');
        return;
      }
    }

    // Incoming call for callee
    if (invite.status == 'ringing' &&
        invite.fromUid.isNotEmpty &&
        invite.fromUid != myUid &&
        (state.status == CallStatus.idle || state.status == CallStatus.ended)) {
      final type = invite.callType == 'video' ? CallType.video : CallType.voice;
      _isCaller = false;
      emit(
        CallState(
          status: CallStatus.ringing,
          callType: type,
          callId: invite.callId,
          callerUid: invite.fromUid,
          callerName: invite.fromName,
          isCameraOn: type == CallType.video,
        ),
      );
      startRingtone();
      showIncomingCallWebNotification(
        callerName: invite.fromName,
        isVideo: type == CallType.video,
        roomId: _roomId ?? '',
      );
      _startNoAnswerTimeout(invite.callId, isCaller: false);
      return;
    }

    // Only react to terminal/accept transitions for the call we are currently in
    if (state.callId != null && invite.callId != state.callId) return;

    if (invite.status == 'accepted' &&
        _isCaller &&
        state.status == CallStatus.calling) {
      debugPrint('[CALL] <- call-accept received');
      _noAnswerTimer?.cancel();
      emit(state.copyWith(status: CallStatus.connecting));
      _startConnectingTimeout(invite.callId);
      return;
    }

    if (invite.status == 'rejected' &&
        _isCaller &&
        state.status == CallStatus.calling) {
      debugPrint('[CALL] <- call-reject received');
      _cleanupToEnded(
        error: '${invite.fromName.isNotEmpty ? "Call" : "Call"} declined.',
      );
      return;
    }

    if ((invite.status == 'cancelled' || invite.status == 'ended') &&
        state.isActive) {
      debugPrint('[CALL] <- remote ${invite.status}');
      _cleanupToEnded();
    }
  }

  /// Start a voice call.
  Future<void> startVoiceCall(String roomId) =>
      _startCall(roomId, CallType.voice);

  /// Start a video call.
  Future<void> startVideoCall(String roomId) =>
      _startCall(roomId, CallType.video);

  Future<void> _startCall(String roomId, CallType type) async {
    if (state.status != CallStatus.idle && state.status != CallStatus.ended) {
      return;
    }
    await initForRoom(roomId);

    final callId = const Uuid().v4();
    _isCaller = true;

    debugPrint('[CALL] starting ${type.name} call callId=$callId');
    emit(
      CallState(
        status: CallStatus.calling,
        callType: type,
        callId: callId,
        isCameraOn: type == CallType.video,
      ),
    );

    try {
      if (!await _ensurePermissions(type)) {
        emit(
          const CallState(
            status: CallStatus.ended,
            error: 'Microphone or Camera permission denied.',
          ),
        );
        _resetToIdleSoon();
        return;
      }

      await _renderersReady;
      final localStream = await _signaling!.initLocalStream(
        audio: true,
        video: type == CallType.video,
      );
      localRenderer.srcObject = localStream;
      if (!isClosed) {
        emit(state.copyWith(isSpeakerOn: _signaling!.isSpeakerOn));
      }

      // Create offer first (clears stale signaling and writes offer) before
      // ringing the callee, so the offer is ready immediately on accept.
      await _signaling!.createOffer(callId);

      await _signaling!.sendCallEvent(
        eventType: 'call-invite',
        callId: callId,
        status: 'ringing',
        callType: type.name,
        fromName: AuthService.displayName,
      );
      _startNoAnswerTimeout(callId, isCaller: true);
    } catch (e, stack) {
      debugPrint('[CALL] startCall error: $e\n$stack');
      await _signaling?.closePeer(clearSignaling: true);
      emit(
        CallState(
          status: CallStatus.ended,
          error: _friendlyCallError(e, type),
        ),
      );
      _resetToIdleSoon();
    }
  }

  /// Callee accepts the incoming call.
  Future<void> acceptCall() async {
    if (state.status != CallStatus.ringing || state.callId == null) return;
    final callId = state.callId!;
    final type = state.callType;

    debugPrint('[CALL] accepting callId=$callId');
    _noAnswerTimer?.cancel();
    stopRingtone();
    clearIncomingCallWebNotification();

    try {
      if (!await _ensurePermissions(type)) {
        await rejectCall();
        return;
      }

      await _renderersReady;
      final localStream = await _signaling!.initLocalStream(
        audio: true,
        video: type == CallType.video,
      );
      localRenderer.srcObject = localStream;
      if (!isClosed) {
        emit(state.copyWith(isSpeakerOn: _signaling!.isSpeakerOn));
      }

      await _signaling!.sendCallEvent(
        eventType: 'call-accept',
        callId: callId,
        status: 'accepted',
      );

      if (state.status != CallStatus.connected) {
        emit(state.copyWith(status: CallStatus.connecting));
        _startConnectingTimeout(callId);
      }
      await _signaling!.createAnswer(callId);
    } catch (e, stack) {
      debugPrint('[CALL] acceptCall error: $e\n$stack');
      await _cleanupToEnded(error: _friendlyCallError(e, type));
    }
  }

  /// Callee declines the incoming call.
  Future<void> rejectCall() async {
    if (state.status != CallStatus.ringing || state.callId == null) return;
    final callId = state.callId!;
    debugPrint('[CALL] rejecting callId=$callId');
    _noAnswerTimer?.cancel();
    stopRingtone();
    clearIncomingCallWebNotification();

    try {
      await _signaling?.sendCallEvent(
        eventType: 'call-reject',
        callId: callId,
        status: 'rejected',
      );
    } catch (_) {}

    await _cleanupToEnded();
  }

  /// Caller cancels or either party ends an active call.
  Future<void> endCall() => _endCallWithError(null);

  Future<void> _endCallWithError(String? error) async {
    if (_isCleaningUp || !state.isActive) return;
    _isCleaningUp = true;

    final callId = state.callId;
    final wasCalling = state.status == CallStatus.calling;
    debugPrint(
      '[CALL] endCall callId=$callId wasCalling=$wasCalling error=$error',
    );

    _noAnswerTimer?.cancel();
    _connectingTimer?.cancel();
    stopRingtone();
    clearIncomingCallWebNotification();

    if (callId != null && _signaling != null) {
      try {
        await _signaling!.sendCallEvent(
          eventType: wasCalling ? 'call-cancel' : 'call-end',
          callId: callId,
          status: wasCalling ? 'cancelled' : 'ended',
        );
      } catch (_) {}
    }

    await _cleanupToEnded(error: error, force: true);
  }

  void _startConnectingTimeout(String callId) {
    _connectingTimer?.cancel();
    _connectingTimer = Timer(iceConnectTimeout, () async {
      if (isClosed) return;
      if (state.callId != callId || state.status != CallStatus.connecting) {
        return;
      }
      debugPrint('[CALL] ICE connect timeout (15s) for callId=$callId');
      await _onPeerFailed();
    });
  }

  /// Maps raw WebRTC / getUserMedia exceptions to clear user-facing messages.
  String _friendlyCallError(Object error, CallType type) {
    final msg = error.toString().toLowerCase();
    final mediaLabel = type == CallType.video
        ? 'Camera or microphone'
        : 'Microphone';

    if (msg.contains('notreadableerror') ||
        msg.contains('device in use') ||
        msg.contains('trackstarterror')) {
      return '$mediaLabel is already in use by another app or browser tab. Close it and try again.';
    }
    if (msg.contains('notallowederror') ||
        msg.contains('permissiondeniederror') ||
        msg.contains('permission denied')) {
      return '$mediaLabel permission was denied. Please allow access in your settings.';
    }
    if (msg.contains('notfounderror') ||
        msg.contains('devicesnotfounderror') ||
        msg.contains('device not found')) {
      return 'No ${mediaLabel.toLowerCase()} was found on this device.';
    }
    if (msg.contains('overconstrainederror') ||
        msg.contains('constraintnotsatisfied')) {
      return '$mediaLabel does not support the requested call quality.';
    }
    if (msg.contains('securityerror') || msg.contains('https')) {
      return '$mediaLabel access requires a secure (HTTPS) connection.';
    }
    return 'Could not start the call. Please check your ${mediaLabel.toLowerCase()} and try again.';
  }

  Future<bool> _ensurePermissions(CallType type) async {
    if (kIsWeb) return true;
    final statuses = await [
      Permission.camera,
      Permission.microphone,
      Permission.bluetoothConnect,
    ].request();
    return statuses[Permission.microphone] == PermissionStatus.granted &&
        (type != CallType.video ||
            statuses[Permission.camera] == PermissionStatus.granted);
  }

  void _startNoAnswerTimeout(String callId, {required bool isCaller}) {
    _noAnswerTimer?.cancel();
    _noAnswerTimer = Timer(noAnswerTimeout, () async {
      if (isClosed) return;
      if (state.callId != callId) return;
      if (state.status != CallStatus.calling &&
          state.status != CallStatus.ringing) {
        return;
      }
      debugPrint('[CALL] no-answer timeout (30s) for callId=$callId');
      if (isCaller) {
        try {
          await _signaling?.sendCallEvent(
            eventType: 'call-cancel',
            callId: callId,
            status: 'cancelled',
          );
        } catch (e) {
          debugPrint('[CALL] no-answer cancel event error: $e');
        }
      }
      await _cleanupToEnded(error: isCaller ? 'No answer.' : null);
    });
  }

  Future<void> _cleanupToEnded({String? error, bool force = false}) async {
    if (_isCleaningUp && !force) return;
    _isCleaningUp = true;

    _durationTimer?.cancel();
    _noAnswerTimer?.cancel();
    _connectingTimer?.cancel();
    stopRingtone();
    clearIncomingCallWebNotification();

    if (!isClosed) {
      emit(CallState(status: CallStatus.ended, error: error));
      _resetToIdleSoon();
    }

    await _signaling?.closePeer(clearSignaling: true);
    localRenderer.srcObject = null;
    remoteRenderer.srcObject = null;
    _isCleaningUp = false;
  }

  void _resetToIdleSoon() {
    Future.delayed(const Duration(seconds: 1), () {
      if (!isClosed && state.status == CallStatus.ended) {
        emit(const CallState());
      }
    });
  }

  /// Toggle mute.
  void toggleMute() {
    final newMuted = !state.isMuted;
    _signaling?.toggleMute(newMuted);
    emit(state.copyWith(isMuted: newMuted));
  }

  /// Toggle camera.
  void toggleCamera() {
    final newCameraState = !state.isCameraOn;
    _signaling?.toggleCamera(newCameraState);
    emit(state.copyWith(isCameraOn: newCameraState));
  }

  /// Toggle speakerphone on mobile platforms.
  Future<void> toggleSpeaker() async {
    final newSpeakerState = !state.isSpeakerOn;
    await _signaling?.setSpeakerphone(newSpeakerState);
    if (!isClosed) {
      emit(state.copyWith(isSpeakerOn: newSpeakerState));
    }
  }

  void _startDurationTimer() {
    _durationTimer?.cancel();
    var seconds = 0;
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      seconds++;
      if (!isClosed) {
        emit(state.copyWith(callDuration: Duration(seconds: seconds)));
      }
    });
  }

  @override
  Future<void> close() async {
    _durationTimer?.cancel();
    _noAnswerTimer?.cancel();
    _connectingTimer?.cancel();
    stopRingtone();
    clearIncomingCallWebNotification();
    await _inviteSub?.cancel();
    await _remoteStreamSub?.cancel();
    await _connStateSub?.cancel();
    await _iceStateSub?.cancel();
    await _signaling?.dispose();
    await localRenderer.dispose();
    await remoteRenderer.dispose();
    return super.close();
  }
}
