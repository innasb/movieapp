import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'sync_player.dart';

/// [SyncPlayer] implementation for mobile (Android/iOS) backed by a
/// [WebViewController].
///
/// Commands (play/pause/seek/load) are sent as JavaScript injections.
/// Player events are detected via a periodic poll (~500 ms) that reads
/// `video.currentTime`, `video.paused` and `video.duration` from the first
/// `<video>` element found in the page (or inside same-origin child iframes).
class MobileSyncPlayer implements SyncPlayer {
  final WebViewController controller;
  final String Function({required int startAtMs, required bool autoplay})
  buildUrl;

  final _eventsCtrl = StreamController<PlayerEvent>.broadcast();
  Timer? _pollTimer;

  bool _lastPaused = true;
  bool _lastEnded = false;
  int _lastPositionMs = -1;
  bool _disposed = false;

  MobileSyncPlayer({required this.controller, required this.buildUrl}) {
    _startPolling();
  }

  // ── JS snippet that finds the first <video> across nested iframes ──────
  static const _queryJs = r'''
(function() {
  function findVideo(doc) {
    try {
      var v = doc.querySelector('video');
      if (v) return v;
      var frames = doc.querySelectorAll('iframe');
      for (var i = 0; i < frames.length; i++) {
        try {
          var fv = findVideo(frames[i].contentDocument || frames[i].contentWindow.document);
          if (fv) return fv;
        } catch(e) {}
      }
    } catch(e) {}
    return null;
  }
  var video = findVideo(document);
  if (!video) return JSON.stringify({found: false});
  return JSON.stringify({
    found: true,
    paused: video.paused,
    ended: !!video.ended,
    currentTime: video.currentTime,
    duration: video.duration || 0
  });
})()
''';

  // ── JS snippet that executes a command on all <video> elements ─────────
  static String _commandJs(String action, {double? timeSec}) {
    return '''
(function() {
  function applyAll(doc) {
    try {
      var vids = doc.querySelectorAll('video');
      for (var i = 0; i < vids.length; i++) {
        try {
          ${action == 'play'
        ? "vids[i].play();"
        : action == 'pause'
        ? "vids[i].pause();"
        : ""}
          ${action == 'seek' && timeSec != null ? "vids[i].currentTime = $timeSec;" : ""}
        } catch(e) {}
      }
      var frames = doc.querySelectorAll('iframe');
      for (var j = 0; j < frames.length; j++) {
        try { applyAll(frames[j].contentDocument || frames[j].contentWindow.document); } catch(e) {}
        try {
          var msgs = [];
          ${action == 'seek' && timeSec != null ? '''
          msgs = [
            JSON.stringify({type:'seek',time:$timeSec}),
            JSON.stringify({action:'seek',currentTime:$timeSec}),
            JSON.stringify({event:'command',func:'seekTo',args:[$timeSec,true]}),
          ];''' : '''
          msgs = [
            JSON.stringify({type:'$action'}),
            JSON.stringify({event:'command',func:'$action'==='play'?'playVideo':'pauseVideo',args:[]}),
          ];'''}
          for (var k = 0; k < msgs.length; k++) {
            try { frames[j].contentWindow.postMessage(msgs[k], '*'); } catch(e) {}
          }
        } catch(e) {}
      }
    } catch(e) {}
  }
  applyAll(document);
})();
''';
  }

  void _startPolling() {
    _pollTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (_disposed) return;
      _poll();
    });
  }

  Future<void> _poll() async {
    try {
      final raw = await controller.runJavaScriptReturningResult(_queryJs);
      if (_disposed) return;

      // On Android runJavaScriptReturningResult wraps the string in quotes.
      String json = raw.toString();
      if (json.startsWith('"') && json.endsWith('"')) {
        json = json.substring(1, json.length - 1);
        // Unescape backslash-escaped chars
        json = json.replaceAll(r'\"', '"');
        json = json.replaceAll(r'\\', r'\');
      }

      final data = jsonDecode(json);
      if (data is! Map || data['found'] != true) return;

      final paused = data['paused'] as bool;
      final ended = data['ended'] as bool? ?? false;
      final currentTime = (data['currentTime'] as num).toDouble();
      final duration = (data['duration'] as num?)?.toDouble();
      final posMs = (currentTime * 1000).round();
      final durMs = duration != null ? (duration * 1000).round() : null;

      if (ended && !_lastEnded) {
        _lastEnded = true;
        _eventsCtrl.add(PlayerEvent('ended', posMs, durationMs: durMs));
      } else if (!ended) {
        _lastEnded = false;
      }

      // Emit play/pause transitions
      if (paused != _lastPaused) {
        _lastPaused = paused;
        _eventsCtrl.add(
          PlayerEvent(paused ? 'pause' : 'play', posMs, durationMs: durMs),
        );
      }

      // Detect seeks: >2s jump since last poll (works whether playing or paused)
      if (_lastPositionMs >= 0) {
        final delta = (posMs - _lastPositionMs).abs();
        if (delta > 2000) {
          _eventsCtrl.add(PlayerEvent('seeked', posMs, durationMs: durMs));
        }
      }

      _lastPositionMs = posMs;

      // Emit timeupdate every poll
      _eventsCtrl.add(PlayerEvent('timeupdate', posMs, durationMs: durMs));
    } catch (e) {
      // Video not loaded yet or cross-origin; silently ignore
      debugPrint('[SYNC-MOBILE] poll error: $e');
    }
  }

  /// Handle `PLAYER_EVENT` JSON forwarded from the WebView's `WatchySync`
  /// JavaScript channel (covers cross-origin embeds like vidlink.pro).
  void handleJsMessage(String raw) {
    if (_disposed) return;
    try {
      final data = jsonDecode(raw);
      if (data is! Map || data['type'] != 'PLAYER_EVENT') return;
      final inner = data['data'];
      if (inner is! Map) return;

      final eventType = inner['event']?.toString();
      final currentTimeSec = (inner['currentTime'] as num?)?.toDouble();
      final durationSec = (inner['duration'] as num?)?.toDouble();
      if (eventType == null || currentTimeSec == null) return;

      final posMs = (currentTimeSec * 1000).round();
      final durMs = durationSec != null ? (durationSec * 1000).round() : null;

      if (eventType == 'play') _lastPaused = false;
      if (eventType == 'pause') _lastPaused = true;
      _lastPositionMs = posMs;

      if (!_eventsCtrl.isClosed) {
        _eventsCtrl.add(PlayerEvent(eventType, posMs, durationMs: durMs));
      }
    } catch (_) {}
  }

  @override
  Stream<PlayerEvent> get events => _eventsCtrl.stream;

  @override
  void play() {
    if (_disposed) return;
    controller.runJavaScript(_commandJs('play')).catchError((_) {});
  }

  @override
  void pause() {
    if (_disposed) return;
    controller.runJavaScript(_commandJs('pause')).catchError((_) {});
  }

  @override
  void seek(int positionMs) {
    if (_disposed) return;
    final sec = positionMs / 1000.0;
    controller.runJavaScript(_commandJs('seek', timeSec: sec)).catchError((_) {});
    _lastPositionMs = positionMs;
  }

  @override
  void load({required int startAtMs, required bool autoplay}) {
    if (_disposed) return;
    final url = buildUrl(startAtMs: startAtMs, autoplay: autoplay);
    debugPrint(
      '[SYNC-MOBILE] load url=$url startAt=${startAtMs}ms autoplay=$autoplay',
    );

    controller.loadRequest(Uri.parse(url)).catchError((_) {});
    _lastPositionMs = startAtMs;
    _lastPaused = !autoplay;
  }

  @override
  void dispose() {
    _disposed = true;
    _pollTimer?.cancel();
    _eventsCtrl.close();
  }
}
