import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import '../sync/sync_player.dart';

/// Stores the wrapper iframe reference so legacy callers (e.g. PlayerPage) work.
html.IFrameElement? _wrapperIframe;

/// Set of registered view IDs to avoid duplicate registration.
final Set<String> _registeredViews = {};

String _buildWrapperHtml(String initialUrl) {
  return '''
<!DOCTYPE html>
<html><head>
<meta charset="utf-8">
<style>
  * { margin: 0; padding: 0; box-sizing: border-box; }
  html, body { width: 100%; height: 100%; overflow: hidden; background: #000; }
  #player-frame { width: 100%; height: 100%; border: none; }
</style>
</head>
<body>
<iframe id="player-frame"
  src="$initialUrl"
  allowfullscreen
  allow="autoplay; fullscreen; encrypted-media"
  referrerpolicy="origin"
></iframe>
<script>
  // === AD BLOCKING ===
  window.open = function() { return null; };
  window.alert = function() {};
  window.confirm = function() { return false; };
  window.prompt = function() { return null; };

  var playerFrame = document.getElementById('player-frame');

  function applyToVideo(videos, action, timeSec) {
    for (var i = 0; i < videos.length; i++) {
      try {
        if (action === 'play') videos[i].play();
        else if (action === 'pause') videos[i].pause();
        else if (action === 'seek' && typeof timeSec === 'number') {
          videos[i].currentTime = timeSec;
        }
      } catch(e) {}
    }
  }

  // === RECEIVE MESSAGES (from Flutter parent OR from inner vidlink iframe) ===
  window.addEventListener('message', function(e) {
    var data = e.data;
    if (typeof data === 'string') {
      try { data = JSON.parse(data); } catch(err) { return; }
    }
    if (!data) return;

    // 1. Events emitted by vidlink.pro -> forward up to Flutter parent
    if (data.type === 'PLAYER_EVENT' && data.data) {
      if (data.data.event && data.data.event !== 'timeupdate') {
        console.log('[SYNC-WEB] player -> flutter:', data.data.event, 't=' + data.data.currentTime);
      }
      try {
        window.parent.postMessage({ watchyEvent: true, payload: data }, '*');
      } catch(err) {}
      return;
    }

    // 2. Commands from Flutter parent -> apply to playerFrame
    if (!data.watchy) return;

    var action = data.action; // 'play' | 'pause' | 'seek' | 'load'
    if (action === 'load' && data.url) {
      console.log('[SYNC-WEB] loading player url:', data.url);
      if (playerFrame) playerFrame.src = data.url;
      return;
    }

    var timeSec = typeof data.time === 'number' ? data.time : null;
    if (action !== 'play' && action !== 'pause' && action !== 'seek') return;

    console.log('[SYNC-WEB] flutter -> player:', action, timeSec !== null ? ('t=' + timeSec) : '');

    // Try direct video element control (if same-origin)
    try { applyToVideo(document.querySelectorAll('video'), action, timeSec); } catch(err) {}

    try {
      var innerDoc = playerFrame.contentDocument || playerFrame.contentWindow.document;
      applyToVideo(innerDoc.querySelectorAll('video'), action, timeSec);
      var nestedFrames = innerDoc.querySelectorAll('iframe');
      for (var j = 0; j < nestedFrames.length; j++) {
        try {
          var nestedDoc = nestedFrames[j].contentDocument || nestedFrames[j].contentWindow.document;
          applyToVideo(nestedDoc.querySelectorAll('video'), action, timeSec);
        } catch(err2) {}
      }
    } catch(err) {}

    // Forward postMessage to the inner iframe (multiple formats)
    if (playerFrame && playerFrame.contentWindow) {
      var msgs = [];
      if (action === 'seek' && timeSec !== null) {
        msgs = [
          JSON.stringify({type: 'seek', time: timeSec}),
          JSON.stringify({action: 'seek', currentTime: timeSec}),
          JSON.stringify({event: 'command', func: 'seekTo', args: [timeSec, true]}),
          JSON.stringify({method: 'setCurrentTime', value: timeSec}),
        ];
      } else {
        msgs = [
          JSON.stringify({type: action}),
          JSON.stringify({event: action}),
          JSON.stringify({action: action}),
          JSON.stringify({command: action}),
          JSON.stringify({method: action}),
          JSON.stringify({event: 'command', func: action === 'play' ? 'playVideo' : 'pauseVideo', args: []}),
          JSON.stringify({type: 'event', event: action}),
          JSON.stringify({type: 'player:' + action}),
        ];
      }
      for (var i = 0; i < msgs.length; i++) {
        try { playerFrame.contentWindow.postMessage(msgs[i], '*'); } catch(err) {}
      }
    }

    // Try clicking play/pause button if same-origin
    if (action === 'play' || action === 'pause') {
      try {
        var innerDoc2 = playerFrame.contentDocument || playerFrame.contentWindow.document;
        var playBtnSelectors = [
          '.jw-icon-playback', '.vjs-play-control', '.plyr__control--overlaid',
          '[aria-label="Play"]', '[aria-label="Pause"]',
          '.play-button', '.pause-button', 'button.play', 'button.pause',
          '.icon-play', '.icon-pause', '[data-plyr="play"]',
        ];
        for (var s = 0; s < playBtnSelectors.length; s++) {
          try {
            var btn = innerDoc2.querySelector(playBtnSelectors[s]);
            if (btn) { btn.click(); break; }
          } catch(err3) {}
        }
      } catch(err) {}
    }
  });

  // === PERIODIC AD CLEANUP ===
  setInterval(function() {
    try {
      var adSelectors = [
        'div[style*="z-index: 9999"]', 'div[style*="z-index:9999"]',
        'div[style*="z-index: 99999"]', 'div[style*="z-index:99999"]',
        'a[target="_blank"]',
      ];
      adSelectors.forEach(function(sel) {
        try {
          document.querySelectorAll(sel).forEach(function(el) {
            if (el.tagName !== 'IFRAME') el.remove();
          });
        } catch(e) {}
      });
    } catch(e) {}
  }, 3000);
</script>
</body></html>
''';
}

Widget buildWebPlayer(String url) {
  final viewId = 'player-${url.hashCode}';

  if (!_registeredViews.contains(viewId)) {
    _registeredViews.add(viewId);

    ui_web.platformViewRegistry.registerViewFactory(viewId, (int id) {
      final blob = html.Blob([_buildWrapperHtml(url)], 'text/html');
      final blobUrl = html.Url.createObjectUrlFromBlob(blob);

      final iframe = html.IFrameElement()
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.border = 'none'
        ..allowFullscreen = true
        ..allow = 'autoplay; fullscreen; encrypted-media'
        ..src = blobUrl;

      _wrapperIframe = iframe;
      return iframe;
    });
  }

  return HtmlElementView(viewType: viewId);
}

/// Send a play or pause command to the wrapper iframe.
void sendPlayerCommand(String command) {
  if (_wrapperIframe == null) return;
  try {
    final message = json.encode({'watchy': true, 'action': command});
    _wrapperIframe!.contentWindow?.postMessage(message, '*');
  } catch (_) {}
}

/// Web implementation of [SyncPlayer] backed by the wrapper `<iframe>`.
class WebSyncPlayer implements SyncPlayer {
  final String baseUrl;
  final String viewId;
  final _eventsCtrl = StreamController<PlayerEvent>.broadcast();
  final _fsCtrl = StreamController<bool>.broadcast();

  html.IFrameElement? _iframe;
  StreamSubscription<html.MessageEvent>? _msgSub;
  StreamSubscription<html.Event>? _fsSub;
  bool _ignoringNextFsExit = false;
  String _pendingUrl;

  Stream<bool> get onFullscreenChanged => _fsCtrl.stream;

  WebSyncPlayer({required this.baseUrl, String? roomKey})
      : viewId = 'sync-player-${roomKey ?? baseUrl.hashCode}-${DateTime.now().microsecondsSinceEpoch}',
        _pendingUrl = baseUrl {
    _msgSub = html.window.onMessage.listen(_handleWindowMessage);
    _fsSub = html.document.onFullscreenChange.listen(_handleFullscreenChange);

    ui_web.platformViewRegistry.registerViewFactory(viewId, (int id) {
      final blob = html.Blob([_buildWrapperHtml(_pendingUrl)], 'text/html');
      final blobUrl = html.Url.createObjectUrlFromBlob(blob);

      final iframe = html.IFrameElement()
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.border = 'none'
        ..allowFullscreen = true
        ..allow = 'autoplay; fullscreen; encrypted-media'
        ..src = blobUrl;

      _iframe = iframe;
      _wrapperIframe = iframe;
      return iframe;
    });
  }

  Widget buildWidget() => HtmlElementView(viewType: viewId);

  Future<void> _handleFullscreenChange(html.Event _) async {
    final fsEl = html.document.fullscreenElement;
    if (fsEl != null) {
      // In Flutter Web, HtmlElementView wraps the <iframe> in a Shadow DOM
      // host (<flt-platform-view>), so fullscreenElement is that host rather
      // than `_iframe` directly. Exit native Top-Layer fullscreen so Flutter
      // expands the player to 100% of the viewport with floating chat &
      // reactions on top.
      _ignoringNextFsExit = true;
      try {
        html.document.exitFullscreen();
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (!_fsCtrl.isClosed) _fsCtrl.add(true);
    } else {
      if (_ignoringNextFsExit) {
        _ignoringNextFsExit = false;
        return;
      }
      if (!_fsCtrl.isClosed) _fsCtrl.add(false);
    }
  }

  void _handleWindowMessage(html.MessageEvent event) {
    dynamic data = event.data;
    if (data is String) {
      try {
        data = jsonDecode(data);
      } catch (_) {
        return;
      }
    }
    if (data is! Map) return;

    Map? payload;
    if (data['watchyEvent'] == true && data['payload'] is Map) {
      payload = data['payload'] as Map;
    } else if (data['type'] == 'PLAYER_EVENT') {
      payload = data;
    }
    if (payload == null || payload['type'] != 'PLAYER_EVENT') return;

    final inner = payload['data'];
    if (inner is! Map) return;
    final eventType = inner['event']?.toString();
    final currentTimeSec = (inner['currentTime'] as num?)?.toDouble();
    final durationSec = (inner['duration'] as num?)?.toDouble();
    if (eventType == null || currentTimeSec == null) return;

    final posMs = (currentTimeSec * 1000).round();
    final durMs = durationSec != null ? (durationSec * 1000).round() : null;
    if (!_eventsCtrl.isClosed) {
      _eventsCtrl.add(PlayerEvent(eventType, posMs, durationMs: durMs));
    }
  }

  void _post(Map<String, dynamic> msg) {
    final win = _iframe?.contentWindow;
    if (win == null) return;
    try {
      win.postMessage(jsonEncode({'watchy': true, ...msg}), '*');
    } catch (_) {}
  }

  String _urlWithParams({required int startAtMs, required bool autoplay}) {
    final uri = Uri.parse(baseUrl);
    final params = Map<String, String>.from(uri.queryParameters);
    params['autoplay'] = autoplay ? 'true' : 'false';
    final sec = (startAtMs / 1000).round();
    if (sec > 0) {
      params['startAt'] = sec.toString();
    } else {
      params.remove('startAt');
    }
    return uri.replace(queryParameters: params).toString();
  }

  @override
  Stream<PlayerEvent> get events => _eventsCtrl.stream;

  @override
  void play() => _post({'action': 'play'});

  @override
  void pause() => _post({'action': 'pause'});

  @override
  void seek(int positionMs) =>
      _post({'action': 'seek', 'time': positionMs / 1000.0});

  @override
  void load({required int startAtMs, required bool autoplay}) {
    final nextUrl = _urlWithParams(startAtMs: startAtMs, autoplay: autoplay);
    _pendingUrl = nextUrl;
    _post({'action': 'load', 'url': nextUrl});
  }

  @override
  void dispose() {
    _msgSub?.cancel();
    _fsSub?.cancel();
    _eventsCtrl.close();
    _fsCtrl.close();
  }
}

/// Factory helper used via conditional import from `web_player.dart`.
SyncPlayer createWebSyncPlayer(String baseUrl, {String? roomKey}) =>
    WebSyncPlayer(baseUrl: baseUrl, roomKey: roomKey);

/// Builds the widget for a [SyncPlayer] created by [createWebSyncPlayer].
Widget buildSyncWebPlayerWidget(SyncPlayer player) {
  if (player is WebSyncPlayer) {
    return player.buildWidget();
  }
  return const SizedBox.shrink();
}

Stream<bool> watchWebFullscreenChanges(SyncPlayer player) {
  if (player is WebSyncPlayer) {
    return player.onFullscreenChanged;
  }
  return const Stream<bool>.empty();
}

void exitWebFullscreen() {
  try {
    if (html.document.fullscreenElement != null) {
      html.document.exitFullscreen();
    }
  } catch (_) {}
}
