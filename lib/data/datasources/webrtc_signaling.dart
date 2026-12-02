import 'dart:async';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

/// Call invite payload stored at `rooms/{roomId}/call/invite`.
class CallInvite {
  final String callId;
  final String fromUid;
  final String fromName;
  final String callType; // 'voice' | 'video'
  /// 'ringing' | 'accepted' | 'rejected' | 'cancelled' | 'ended'
  final String status;
  final int createdAtMs;

  const CallInvite({
    required this.callId,
    required this.fromUid,
    required this.fromName,
    required this.callType,
    required this.status,
    required this.createdAtMs,
  });

  factory CallInvite.fromMap(Map<dynamic, dynamic> map) {
    return CallInvite(
      callId: map['callId']?.toString() ?? '',
      fromUid: map['fromUid']?.toString() ?? '',
      fromName: map['fromName']?.toString() ?? 'Someone',
      callType: map['callType']?.toString() ?? 'voice',
      status: map['status']?.toString() ?? 'ended',
      createdAtMs: (map['createdAt'] as num?)?.toInt() ?? 0,
    );
  }
}

/// WebRTC signaling service using Firebase Realtime Database.
/// Handles call invite/accept/reject/cancel/end events, SDP offer/answer
/// exchange, and ICE candidate negotiation with early-candidate queueing.
class WebRTCSignaling {
  final FirebaseDatabase _database;
  final String roomId;
  final String localUid;

  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  MediaStream? _remoteStream;

  bool _remoteDescriptionSet = false;
  bool _answerApplied = false;
  String? _activeCallId;
  final List<RTCIceCandidate> _pendingRemoteCandidates = [];

  final _remoteStreamController = StreamController<MediaStream>.broadcast();
  Stream<MediaStream> get onRemoteStream => _remoteStreamController.stream;

  final _connectionStateController =
      StreamController<RTCPeerConnectionState>.broadcast();
  Stream<RTCPeerConnectionState> get onConnectionState =>
      _connectionStateController.stream;

  final _iceConnectionStateController =
      StreamController<RTCIceConnectionState>.broadcast();
  Stream<RTCIceConnectionState> get onIceConnectionState =>
      _iceConnectionStateController.stream;

  final List<StreamSubscription> _callSubscriptions = [];

  WebRTCSignaling({
    required this.roomId,
    required this.localUid,
    FirebaseDatabase? database,
  }) : _database = database ?? FirebaseDatabase.instance;

  DatabaseReference get _callRef => _database.ref('rooms/$roomId/call');

  /// ICE servers configuration (STUN + optional TURN from `.env`).
  ///
  /// For users behind symmetric / strict NATs, set `TURN_URL`, `TURN_USERNAME`,
  /// and `TURN_CREDENTIAL` in `.env` (e.g. from Metered.ca or a self-hosted
  /// coturn server).
  static Map<String, dynamic> get _iceServers {
    final servers = <Map<String, dynamic>>[
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
    ];

    final turnUrl = dotenv.env['TURN_URL']?.trim() ?? '';
    final turnUser = dotenv.env['TURN_USERNAME']?.trim() ?? '';
    final turnPass = dotenv.env['TURN_CREDENTIAL']?.trim() ?? '';

    if (turnUrl.isNotEmpty) {
      final urls = turnUrl
          .split(',')
          .map((u) => u.trim())
          .where((u) => u.isNotEmpty)
          .toList();
      servers.add({
        'urls': urls.length == 1 ? urls.first : urls,
        if (turnUser.isNotEmpty) 'username': turnUser,
        if (turnPass.isNotEmpty) 'credential': turnPass,
      });
    } else {
      debugPrint(
        '[CALL] Warning: No TURN_URL configured in .env. Calls behind strict NATs may fail.',
      );
    }

    return {'iceServers': servers};
  }

  /// Listen to incoming call invite state on `rooms/{roomId}/call/invite`.
  /// Subscribing as soon as the user enters the room ensures the callee
  /// receives `call-invite` even if the offer arrives slightly earlier/later.
  Stream<CallInvite?> listenToCallInvite() {
    return _callRef.child('invite').onValue.map((event) {
      final val = event.snapshot.value;
      if (val == null || val is! Map) return null;
      return CallInvite.fromMap(Map<dynamic, dynamic>.from(val));
    });
  }

  /// Publish a call lifecycle event (`call-invite`, `call-accept`,
  /// `call-reject`, `call-cancel`, `call-end`).
  Future<void> sendCallEvent({
    required String eventType,
    required String callId,
    required String status,
    String? callType,
    String? fromName,
  }) async {
    debugPrint('[CALL] -> event=$eventType callId=$callId status=$status');
    final updates = <String, dynamic>{
      'callId': callId,
      'status': status,
      'lastEvent': eventType,
      'updatedAt': ServerValue.timestamp,
      'updatedBy': localUid,
    };
    if (eventType == 'call-invite') {
      updates['fromUid'] = localUid;
      updates['fromName'] = fromName ?? 'Someone';
      updates['callType'] = callType ?? 'voice';
      updates['createdAt'] = ServerValue.timestamp;
    }

    await _callRef.child('invite').update(updates);
    await _callRef.child('events').push().set({
      'type': eventType,
      'callId': callId,
      'fromUid': localUid,
      if (fromName != null) 'fromName': fromName,
      if (callType != null) 'callType': callType,
      'timestamp': ServerValue.timestamp,
    });
  }

  /// Initialize WebRTC and get local media stream.
  Future<MediaStream> initLocalStream({
    bool audio = true,
    bool video = false,
  }) async {
    final mediaConstraints = <String, dynamic>{
      'audio': audio,
      'video': video
          ? {
              'facingMode': 'user',
              'width': {'ideal': 320},
              'height': {'ideal': 240},
            }
          : false,
    };

    _localStream = await navigator.mediaDevices.getUserMedia(mediaConstraints);
    for (final track in _localStream!.getAudioTracks()) {
      track.enabled = audio;
    }
    await routeAudioAutomatically();
    debugPrint(
      '[CALL] local stream acquired (audio=$audio, video=$video, '
      'audioTracks=${_localStream!.getAudioTracks().length})',
    );
    return _localStream!;
  }

  /// Create peer connection and set up event handlers.
  Future<void> _createPeerConnection(String callId) async {
    _activeCallId = callId;
    _remoteDescriptionSet = false;
    _answerApplied = false;
    _pendingRemoteCandidates.clear();

    _peerConnection = await createPeerConnection(_iceServers);
    debugPrint('[CALL] RTCPeerConnection created for callId=$callId');

    if (_localStream != null) {
      for (final track in _localStream!.getTracks()) {
        await _peerConnection!.addTrack(track, _localStream!);
      }
    }

    _peerConnection!.onTrack = (RTCTrackEvent event) async {
      debugPrint(
        '[CALL] onTrack fired (kind=${event.track.kind}, '
        'streams=${event.streams.length})',
      );
      event.track.enabled = true;
      if (event.streams.isNotEmpty) {
        _remoteStream = event.streams[0];
      } else {
        _remoteStream ??= await createLocalMediaStream('remote-$callId');
        await _remoteStream!.addTrack(event.track);
      }
      for (final track in _remoteStream!.getAudioTracks()) {
        track.enabled = true;
      }
      if (!_remoteStreamController.isClosed) {
        _remoteStreamController.add(_remoteStream!);
      }
    };

    _peerConnection!.onAddStream = (MediaStream stream) {
      debugPrint('[CALL] onAddStream fired');
      _remoteStream = stream;
      if (!_remoteStreamController.isClosed) {
        _remoteStreamController.add(_remoteStream!);
      }
    };

    _peerConnection!.onIceCandidate = (RTCIceCandidate candidate) {
      if (candidate.candidate == null || candidate.candidate!.isEmpty) return;
      debugPrint('[CALL] -> local ICE candidate');
      _callRef.child('candidates/$localUid').push().set({
        'callId': callId,
        'candidate': candidate.candidate,
        'sdpMid': candidate.sdpMid,
        'sdpMLineIndex': candidate.sdpMLineIndex,
      }).catchError((e) {
        debugPrint('[CALL] failed to write ICE candidate: $e');
      });
    };

    _peerConnection!.onConnectionState = (RTCPeerConnectionState state) {
      debugPrint('[CALL] RTCPeerConnectionState = $state');
      if (!_connectionStateController.isClosed) {
        _connectionStateController.add(state);
      }
    };

    _peerConnection!.onIceConnectionState = (RTCIceConnectionState state) {
      debugPrint('[CALL] RTCIceConnectionState = $state');
      if (!_iceConnectionStateController.isClosed) {
        _iceConnectionStateController.add(state);
      }
    };
  }

  Future<void> _flushQueuedCandidates() async {
    if (_peerConnection == null || !_remoteDescriptionSet) return;
    if (_pendingRemoteCandidates.isNotEmpty) {
      debugPrint(
        '[CALL] flushing ${_pendingRemoteCandidates.length} queued ICE candidates',
      );
    }
    for (final c in _pendingRemoteCandidates) {
      try {
        await _peerConnection!.addCandidate(c);
      } catch (e) {
        debugPrint('[CALL] addCandidate (flushed) error: $e');
      }
    }
    _pendingRemoteCandidates.clear();
  }

  /// Create an offer (caller side) and listen for answer + ICE candidates.
  Future<void> createOffer(String callId) async {
    debugPrint('[CALL] creating offer for callId=$callId...');
    // Clear any stale offer/answer/candidates from a previous call
    await _callRef.child('offer').remove();
    await _callRef.child('answer').remove();
    await _callRef.child('candidates').remove();

    await _createPeerConnection(callId);
    if (_peerConnection == null || _activeCallId != callId) return;

    final offer = await _peerConnection!.createOffer(<String, dynamic>{
      'mandatory': {'OfferToReceiveAudio': true, 'OfferToReceiveVideo': true},
    });
    if (_peerConnection == null || _activeCallId != callId) return;
    await _peerConnection!.setLocalDescription(offer);
    if (_peerConnection == null || _activeCallId != callId) return;

    await _callRef.child('offer').set({
      'callId': callId,
      'sdp': offer.sdp,
      'type': offer.type,
      'from': localUid,
    });
    if (_peerConnection == null || _activeCallId != callId) return;
    debugPrint('[CALL] -> offer written to RTDB');

    // Listen for remote answer matching this callId
    final answerSub = _callRef.child('answer').onValue.listen(
      (event) async {
        final val = event.snapshot.value;
        if (val == null || val is! Map || _answerApplied) return;
        final data = Map<dynamic, dynamic>.from(val);
        if (data['callId'] != callId || data['from'] == localUid) return;

        final sdp = data['sdp']?.toString();
        final type = data['type']?.toString();
        if (sdp == null || type == null) return;

        _answerApplied = true;
        debugPrint('[CALL] <- received answer for callId=$callId');
        try {
          final answer = RTCSessionDescription(sdp, type);
          await _peerConnection?.setRemoteDescription(answer);
          _remoteDescriptionSet = true;
          await _flushQueuedCandidates();
        } catch (e) {
          debugPrint('[CALL] setRemoteDescription(answer) error: $e');
        }
      },
      onError: (e) => debugPrint('[CALL] answer listener error: $e'),
    );
    _callSubscriptions.add(answerSub);

    _listenForRemoteCandidates(callId);
  }

  /// Accept an incoming call (callee side): wait for offer if needed, set
  /// remote description, flush ICE candidates, and write answer.
  Future<void> createAnswer(String callId) async {
    debugPrint('[CALL] creating answer for callId=$callId...');
    await _createPeerConnection(callId);
    if (_peerConnection == null || _activeCallId != callId) return;

    final offerData = await _waitForOffer(callId);
    if (_peerConnection == null || _activeCallId != callId) return;

    final offerSdp = offerData['sdp']?.toString();
    final offerType = offerData['type']?.toString();
    if (offerSdp == null || offerType == null) {
      throw Exception('Invalid offer payload received.');
    }
    final offer = RTCSessionDescription(offerSdp, offerType);

    await _peerConnection!.setRemoteDescription(offer);
    if (_peerConnection == null || _activeCallId != callId) return;
    _remoteDescriptionSet = true;
    await _flushQueuedCandidates();

    final answer = await _peerConnection!.createAnswer();
    if (_peerConnection == null || _activeCallId != callId) return;
    await _peerConnection!.setLocalDescription(answer);
    if (_peerConnection == null || _activeCallId != callId) return;

    await _callRef.child('answer').set({
      'callId': callId,
      'sdp': answer.sdp,
      'type': answer.type,
      'from': localUid,
    });
    if (_peerConnection == null || _activeCallId != callId) return;
    debugPrint('[CALL] -> answer written to RTDB');

    _listenForRemoteCandidates(callId);
  }

  Future<Map<dynamic, dynamic>> _waitForOffer(String callId) async {
    final completer = Completer<Map<dynamic, dynamic>>();
    StreamSubscription? sub;
    sub = _callRef.child('offer').onValue.listen(
      (event) {
        final val = event.snapshot.value;
        if (val is Map && val['callId'] == callId && !completer.isCompleted) {
          completer.complete(Map<dynamic, dynamic>.from(val));
          sub?.cancel();
        }
      },
      onError: (e) {
        if (!completer.isCompleted) completer.completeError(e);
      },
    );
    try {
      return await completer.future.timeout(const Duration(seconds: 10));
    } finally {
      await sub.cancel();
    }
  }

  /// Listen for ICE candidates from the remote peer, queueing any that arrive
  /// before `setRemoteDescription` completes.
  void _listenForRemoteCandidates(String callId) {
    final candidatesRef = _callRef.child('candidates');

    final sub = candidatesRef.onChildAdded.listen(
      (event) {
        final senderUid = event.snapshot.key;
        if (senderUid == null || senderUid == localUid) return;

        final candidateSub = candidatesRef.child(senderUid).onChildAdded.listen(
          (candidateEvent) {
            final val = candidateEvent.snapshot.value;
            if (val == null || val is! Map) return;
            final data = Map<dynamic, dynamic>.from(val);
            if (data['callId'] != null && data['callId'] != callId) return;

            final candidate = RTCIceCandidate(
              data['candidate'] as String?,
              data['sdpMid'] as String?,
              (data['sdpMLineIndex'] as num?)?.toInt(),
            );

            if (_remoteDescriptionSet && _peerConnection != null) {
              debugPrint('[CALL] <- adding remote ICE candidate from $senderUid');
              _peerConnection!.addCandidate(candidate).catchError((e) {
                debugPrint('[CALL] addCandidate error: $e');
              });
            } else {
              debugPrint('[CALL] <- queueing early ICE candidate from $senderUid');
              _pendingRemoteCandidates.add(candidate);
            }
          },
          onError: (e) => debugPrint('[CALL] candidate stream error: $e'),
        );
        _callSubscriptions.add(candidateSub);
      },
      onError: (e) => debugPrint('[CALL] candidates root stream error: $e'),
    );
    _callSubscriptions.add(sub);
  }

  /// Toggle microphone mute.
  void toggleMute(bool muted) {
    if (_localStream != null) {
      for (final track in _localStream!.getAudioTracks()) {
        track.enabled = !muted;
      }
    }
  }

  /// Toggle camera on/off.
  void toggleCamera(bool enabled) {
    if (_localStream != null) {
      for (final track in _localStream!.getVideoTracks()) {
        track.enabled = enabled;
      }
    }
  }

  bool _isSpeakerOn = true;
  bool get isSpeakerOn => _isSpeakerOn;

  /// Automatically route call audio to connected Bluetooth/wired headphones if
  /// present; otherwise default to speakerphone on mobile.
  Future<bool> routeAudioAutomatically() async {
    if (kIsWeb) return true;
    try {
      await Helper.setSpeakerphoneOnButPreferBluetooth();
      // Re-apply shortly after AudioSwitch finishes activating on Android.
      Future.delayed(const Duration(milliseconds: 500), () async {
        try {
          await Helper.setSpeakerphoneOnButPreferBluetooth();
        } catch (_) {}
      });
      final devices = await navigator.mediaDevices.enumerateDevices();
      final hasHeadset = devices.any((d) {
        if (d.kind != 'audiooutput') return false;
        final id = d.deviceId.toLowerCase();
        final label = d.label.toLowerCase();
        return id.contains('bluetooth') ||
            id.contains('headset') ||
            id.contains('wired') ||
            id.contains('usb') ||
            label.contains('bluetooth') ||
            label.contains('headset') ||
            label.contains('headphone') ||
            label.contains('wired') ||
            label.contains('earphone');
      });
      _isSpeakerOn = !hasHeadset;
      debugPrint('[CALL] routeAudioAutomatically: hasHeadset=$hasHeadset');
      return _isSpeakerOn;
    } catch (e) {
      debugPrint('[CALL] routeAudioAutomatically error: $e');
      return _isSpeakerOn;
    }
  }

  /// Route audio to speakerphone or earpiece on mobile platforms.
  Future<void> setSpeakerphone(bool enabled) async {
    if (kIsWeb) return;
    try {
      await Helper.setSpeakerphoneOn(enabled);
      _isSpeakerOn = enabled;
      debugPrint('[CALL] speakerphone=$enabled');
    } catch (e) {
      debugPrint('[CALL] setSpeakerphoneOn error: $e');
    }
  }

  /// Close peer connection, stop all tracks, and cancel active call listeners.
  Future<void> closePeer({bool clearSignaling = false}) async {
    debugPrint(
      '[CALL] cleaning up peer connection & tracks (clear=$clearSignaling)',
    );
    _activeCallId = null;
    for (final sub in _callSubscriptions) {
      await sub.cancel();
    }
    _callSubscriptions.clear();

    _pendingRemoteCandidates.clear();
    _remoteDescriptionSet = false;
    _answerApplied = false;

    try {
      await _peerConnection?.close();
    } catch (_) {}
    _peerConnection = null;

    if (_localStream != null) {
      for (final track in _localStream!.getTracks()) {
        try {
          track.stop();
        } catch (_) {}
      }
      try {
        await _localStream!.dispose();
      } catch (_) {}
      _localStream = null;
    }

    if (_remoteStream != null) {
      for (final track in _remoteStream!.getTracks()) {
        try {
          track.stop();
        } catch (_) {}
      }
      _remoteStream = null;
    }

    if (clearSignaling) {
      try {
        await _callRef.child('offer').remove();
        await _callRef.child('answer').remove();
        await _callRef.child('candidates').remove();
      } catch (_) {}
    }
  }

  /// End the call and clean up.
  Future<void> hangUp() => closePeer(clearSignaling: true);

  /// Dispose all resources.
  Future<void> dispose() async {
    await closePeer(clearSignaling: false);
    await _remoteStreamController.close();
    await _connectionStateController.close();
    await _iceConnectionStateController.close();
  }

  MediaStream? get localStream => _localStream;
  MediaStream? get remoteStream => _remoteStream;
  RTCPeerConnection? get peerConnection => _peerConnection;
}
