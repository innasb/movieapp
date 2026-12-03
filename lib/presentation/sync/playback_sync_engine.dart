import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../core/utils/server_clock.dart';
import '../../domain/entities/watch_room.dart';
import 'sync_player.dart';

typedef BroadcastPlaybackFn = Future<void> Function({
  required bool isPlaying,
  int? positionMs,
  String reason,
});

typedef RemoteSyncNotifyFn = void Function({
  required bool isPlaying,
  required int positionMs,
  required String updatedByUid,
  required String reason,
});

/// Coordinates bidirectional playback sync between Firebase [PlaybackState]
/// and a [SyncPlayer].
class PlaybackSyncEngine {
  static const int driftThresholdMs = 1000;
  static const Duration seekDebounceDuration = Duration(milliseconds: 400);
  static const Duration remoteGuardDuration = Duration(milliseconds: 1800);
  static const Duration driftCorrectionCooldown = Duration(seconds: 5);
  static const Duration bufferStallTimeout = Duration(seconds: 3);

  final SyncPlayer player;
  final String localClientId;
  final BroadcastPlaybackFn onBroadcastState;
  final ValueChanged<bool> onBufferingChanged;
  final RemoteSyncNotifyFn? onRemoteApplied;

  StreamSubscription<PlayerEvent>? _playerSub;
  Timer? _seekDebounceTimer;
  Timer? _verifyTimer;
  Timer? _bufferWatchdog;

  DateTime _remoteGuardUntil = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastDriftSeekAt = DateTime.fromMillisecondsSinceEpoch(0);

  String? _lastAppliedVersionKey;
  PlaybackState? _lastRoomState;
  bool _hasInitialSync = false;

  bool _localIsPlaying = false;
  int _localPositionMs = 0;
  bool _isLocalBuffering = false;
  bool _isEnded = false;

  PlaybackSyncEngine({
    required this.player,
    required this.localClientId,
    required this.onBroadcastState,
    required this.onBufferingChanged,
    this.onRemoteApplied,
  }) {
    _playerSub = player.events.listen(
      _onPlayerEvent,
      onError: (e) => debugPrint('[SYNC] player event stream error: $e'),
    );
  }

  bool get isRemoteUpdate => DateTime.now().isBefore(_remoteGuardUntil);
  int get localPositionMs => _localPositionMs;
  bool get localIsPlaying => _localIsPlaying;
  bool get isEnded => _isEnded;

  void _armRemoteGuard([Duration? duration]) {
    _remoteGuardUntil = DateTime.now().add(duration ?? remoteGuardDuration);
  }

  /// Apply a room [PlaybackState] snapshot (from initial fetch, stream, or
  /// reconnect).
  void onRoomState(PlaybackState ps, {bool forceResync = false}) {
    final nowMs = ServerClock.instance.nowMs();
    final expectedMs = ps.expectedPositionMs(nowMs);

    if (!forceResync && ps.versionKey == _lastAppliedVersionKey) {
      return;
    }
    _lastAppliedVersionKey = ps.versionKey;
    _lastRoomState = ps;

    // Prevent feedback loop: ignore our own writes (unless this is initial
    // join / reconnect resync).
    if (_hasInitialSync && !forceResync && ps.originId == localClientId) {
      debugPrint('[SYNC] <- skipping own echo origin=$localClientId seq=${ps.seq}');
      _localIsPlaying = ps.isPlaying;
      _localPositionMs = expectedMs;
      _restartBufferWatchdog();
      return;
    }

    debugPrint('[SYNC] <- apply remote state seq=${ps.seq} reason=${ps.reason} '
        'playing=${ps.isPlaying} pos=${ps.positionMs}ms '
        'updatedAt=${ps.updatedAtMs} expectedNow=${expectedMs}ms '
        'by=${ps.updatedBy}');

    _armRemoteGuard();

    if (!_hasInitialSync || forceResync) {
      _hasInitialSync = true;
      _localIsPlaying = ps.isPlaying;
      _localPositionMs = expectedMs;
      player.load(startAtMs: expectedMs, autoplay: ps.isPlaying);
      _restartBufferWatchdog();
      return;
    }

    final needPlayToggle = ps.isPlaying != _localIsPlaying;
    final driftMs = (expectedMs - _localPositionMs).abs();
    final needSeek = driftMs > driftThresholdMs || ps.reason == 'seek';

    if (needSeek) {
      debugPrint('[SYNC] seeking player to ${expectedMs}ms (drift=${driftMs}ms)');
      player.seek(expectedMs);
      _localPositionMs = expectedMs;
    }

    if (needPlayToggle) {
      if (ps.isPlaying) {
        player.play();
      } else {
        player.pause();
      }
      _localIsPlaying = ps.isPlaying;
    }

    _restartBufferWatchdog();

    onRemoteApplied?.call(
      isPlaying: ps.isPlaying,
      positionMs: expectedMs,
      updatedByUid: ps.updatedBy,
      reason: ps.reason,
    );

    // Cross-origin embeds (e.g. vidlink.pro) may ignore postMessage play/pause/seek.
    // Verify after 1.2s; if it didn't take effect, reload with startAt & autoplay.
    _verifyTimer?.cancel();
    _verifyTimer = Timer(const Duration(milliseconds: 1200), () {
      if (_lastRoomState == null) return;
      final latest = _lastRoomState!;
      final latestExpected = latest.expectedPositionMs(ServerClock.instance.nowMs());
      final stillWrongPlay = _localIsPlaying != latest.isPlaying;
      final stillDrifted = (latestExpected - _localPositionMs).abs() > 2500;
      if (stillWrongPlay || (needSeek && stillDrifted)) {
        debugPrint('[SYNC] postMessage fallback -> reload(startAt=${latestExpected}ms, '
            'autoplay=${latest.isPlaying})');
        _armRemoteGuard(const Duration(milliseconds: 2500));
        player.load(startAtMs: latestExpected, autoplay: latest.isPlaying);
        _localIsPlaying = latest.isPlaying;
        _localPositionMs = latestExpected;
      }
    });
  }

  /// Triggered when the local user taps the in-app Sync Play/Pause button.
  Future<void> localTogglePlayPause() async {
    final nextPlaying = !(_lastRoomState?.isPlaying ?? _localIsPlaying);
    final posMs = _currentEstimatedPositionMs();
    debugPrint('[SYNC] -> local button ${nextPlaying ? "play" : "pause"} @ ${posMs}ms');

    _armRemoteGuard();
    _localIsPlaying = nextPlaying;
    _localPositionMs = posMs;
    if (nextPlaying) {
      player.play();
    } else {
      player.pause();
    }
    _restartBufferWatchdog();

    await onBroadcastState(
      isPlaying: nextPlaying,
      positionMs: posMs,
      reason: nextPlaying ? 'play' : 'pause',
    );
  }

  /// Triggered when the local user seeks via an in-app control.
  Future<void> localSeekTo(int positionMs) async {
    final clamped = positionMs < 0 ? 0 : positionMs;
    final playing = _lastRoomState?.isPlaying ?? _localIsPlaying;
    debugPrint('[SYNC] -> local seek @ ${clamped}ms');

    _armRemoteGuard();
    _localPositionMs = clamped;
    player.seek(clamped);

    await onBroadcastState(
      isPlaying: playing,
      positionMs: clamped,
      reason: 'seek',
    );
  }

  int _currentEstimatedPositionMs() {
    if (_localPositionMs > 0) return _localPositionMs;
    if (_lastRoomState != null) {
      return _lastRoomState!.expectedPositionMs(ServerClock.instance.nowMs());
    }
    return 0;
  }

  void _onPlayerEvent(PlayerEvent ev) {
    _localPositionMs = ev.positionMs;

    if (ev.type == 'ended') {
      _isEnded = true;
    } else if (ev.durationMs != null && ev.durationMs! > 10000) {
      if (ev.positionMs >= ev.durationMs! - 2000) {
        _isEnded = true;
      } else if (ev.positionMs < ev.durationMs! - 5000) {
        _isEnded = false;
      }
    }

    if (ev.type == 'timeupdate') {
      if (_isLocalBuffering) {
        _isLocalBuffering = false;
        onBufferingChanged(false);
      }
      _restartBufferWatchdog();
      _checkDrift(ev.positionMs);
      return;
    }

    if (isRemoteUpdate) {
      debugPrint('[SYNC] ignoring player ${ev.type} @ ${ev.positionMs}ms (isRemoteUpdate)');
      if (ev.type == 'play') _localIsPlaying = true;
      if (ev.type == 'pause') _localIsPlaying = false;
      return;
    }

    switch (ev.type) {
      case 'play':
        _localIsPlaying = true;
        _restartBufferWatchdog();
        debugPrint('[SYNC] -> player play @ ${ev.positionMs}ms');
        onBroadcastState(
          isPlaying: true,
          positionMs: ev.positionMs,
          reason: 'play',
        );
        break;

      case 'pause':
        _localIsPlaying = false;
        _bufferWatchdog?.cancel();
        if (_isLocalBuffering) {
          _isLocalBuffering = false;
          onBufferingChanged(false);
        }
        debugPrint('[SYNC] -> player pause @ ${ev.positionMs}ms');
        onBroadcastState(
          isPlaying: false,
          positionMs: ev.positionMs,
          reason: 'pause',
        );
        break;

      case 'seeked':
        // Debounce scrubbing so only the final seek position is broadcast.
        _seekDebounceTimer?.cancel();
        _seekDebounceTimer = Timer(seekDebounceDuration, () {
          debugPrint('[SYNC] -> player seeked (debounced) @ ${ev.positionMs}ms');
          onBroadcastState(
            isPlaying: _localIsPlaying,
            positionMs: ev.positionMs,
            reason: 'seek',
          );
        });
        break;
    }
  }

  void _checkDrift(int actualMs) {
    final room = _lastRoomState;
    if (room == null || !room.isPlaying || isRemoteUpdate) return;
    final now = DateTime.now();
    if (now.difference(_lastDriftSeekAt) < driftCorrectionCooldown) return;

    final expectedMs = room.expectedPositionMs(ServerClock.instance.nowMs());
    final drift = (actualMs - expectedMs).abs();
    if (drift > driftThresholdMs) {
      debugPrint('[SYNC] drift=${drift}ms (> ${driftThresholdMs}ms): '
          'actual=${actualMs}ms expected=${expectedMs}ms -> seeking');
      _lastDriftSeekAt = now;
      _armRemoteGuard();
      player.seek(expectedMs);
      _localPositionMs = expectedMs;
    }
  }

  void _restartBufferWatchdog() {
    _bufferWatchdog?.cancel();
    if (!_localIsPlaying) return;
    _bufferWatchdog = Timer(bufferStallTimeout, () {
      if (!_isLocalBuffering && _localIsPlaying) {
        _isLocalBuffering = true;
        debugPrint('[SYNC] local player stalled -> buffering=true');
        onBufferingChanged(true);
      }
    });
  }

  void dispose() {
    _playerSub?.cancel();
    _seekDebounceTimer?.cancel();
    _verifyTimer?.cancel();
    _bufferWatchdog?.cancel();
  }
}
