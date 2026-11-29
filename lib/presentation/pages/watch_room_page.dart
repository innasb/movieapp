import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:share_plus/share_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';
import 'package:webview_windows/webview_windows.dart' as win_web;
import '../../core/utils/config.dart';
import '../../core/utils/auth_service.dart';
import '../../data/datasources/room_remote_data_source.dart';
import '../../data/datasources/chat_remote_data_source.dart';
import '../cubits/watch_room_cubit.dart';
import '../cubits/watch_room_state.dart';
import '../cubits/chat_cubit.dart';
import '../cubits/call_cubit.dart';
import '../cubits/call_state.dart';
import '../widgets/chat_panel.dart';
import '../widgets/call_controls.dart';
import '../widgets/disconnect_overlay.dart';
import '../widgets/web_player.dart';
import '../sync/sync_player.dart';
import '../sync/mobile_sync_player.dart';
import '../sync/playback_sync_engine.dart';
import '../../domain/entities/watch_room.dart';

class WatchRoomPage extends StatefulWidget {
  final String roomId;
  const WatchRoomPage({super.key, required this.roomId});

  @override
  State<WatchRoomPage> createState() => _WatchRoomPageState();
}

class _WatchRoomPageState extends State<WatchRoomPage> {
  late WebViewController _webCtrl;
  final win_web.WebviewController _winWebCtrl = win_web.WebviewController();
  bool _isWinWebInitialized = false;
  bool _isLoading = true;
  bool _chatVisible = false;
  bool _showRoomCode = true;

  // Sync tracking
  SyncPlayer? _webSyncPlayer;
  SyncPlayer? _mobileSyncPlayer;
  PlaybackSyncEngine? _syncEngine;
  StreamSubscription<WatchRoom>? _reconnectSub;

  // Pending state to init sync engine once WebView page is loaded on mobile
  WatchRoomActive? _pendingInitState;
  String? _pendingInitUrl;
  BuildContext? _pendingInitCtx;

  @override
  void dispose() {
    _reconnectSub?.cancel();
    _syncEngine?.dispose();
    _webSyncPlayer?.dispose();
    _mobileSyncPlayer?.dispose();
    super.dispose();
  }

  static const _allowedHosts = [
    'vidlink.pro', 'vidplay.online', 'vidplay.site',
    'dokicloud.one', 'rabbitstream.net', 'megacloud.tv',
    'rapid-cloud.co', 'multiembed.mov', 'embedsu.com',
  ];

  bool _isAllowedUrl(String url) {
    try {
      final uri = Uri.parse(url);
      if (['about', 'javascript', 'data', 'blob'].contains(uri.scheme)) return true;
      return _allowedHosts.any((h) => uri.host == h || uri.host.endsWith('.$h'));
    } catch (_) { return false; }
  }

  void _initWebView(String videoUrl) {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      _initWinWebView(videoUrl);
      return;
    }
    if (kIsWeb) {
      if (_isLoading && mounted) {
        Future.microtask(() {
          if (mounted) setState(() => _isLoading = false);
        });
      }
      return;
    }

    late final PlatformWebViewControllerCreationParams params;
    if (WebViewPlatform.instance is WebKitWebViewPlatform) {
      params = WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
      );
    } else {
      params = const PlatformWebViewControllerCreationParams();
    }

    _webCtrl = WebViewController.fromPlatformCreationParams(params);

    if (_webCtrl.platform is AndroidWebViewController) {
      AndroidWebViewController.enableDebugging(true);
      (_webCtrl.platform as AndroidWebViewController)
          .setMediaPlaybackRequiresUserGesture(false);
    }

    _webCtrl.setJavaScriptMode(JavaScriptMode.unrestricted);
    _webCtrl.setBackgroundColor(Colors.black);
    _webCtrl.addJavaScriptChannel(
      'WatchySync',
      onMessageReceived: (msg) {
        final p = _mobileSyncPlayer;
        if (p is MobileSyncPlayer) {
          p.handleJsMessage(msg.message);
        }
      },
    );
    _webCtrl.setNavigationDelegate(NavigationDelegate(
      onNavigationRequest: (req) {
        if (_isAllowedUrl(req.url)) {
          if (req.isMainFrame && !_isAllowedUrl(req.url)) return NavigationDecision.prevent; // Redundant but explicit
          return NavigationDecision.navigate;
        }
        
        debugPrint('⛔ Blocked ad navigation: \${req.url}');
        return NavigationDecision.prevent;
      },
      onPageFinished: (_) {
        _webCtrl.runJavaScript(_playerCss);
        _webCtrl.runJavaScript(_mobileSyncBridgeJs);
        if (_isLoading && mounted) setState(() => _isLoading = false);
        // Now that the WebView has a page loaded, init the sync engine
        _initMobileSyncIfPending();
      },
    ));
    _webCtrl.loadRequest(Uri.parse(videoUrl));
  }

  Future<void> _initWinWebView(String videoUrl) async {
    try {
      await _winWebCtrl.initialize();
      await _winWebCtrl.setBackgroundColor(Colors.black);
      await _winWebCtrl.loadUrl(videoUrl);
      
      // Inject CSS
      await _winWebCtrl.addScriptToExecuteOnDocumentCreated(_playerCss);
      
      if (mounted) {
        setState(() {
          _isWinWebInitialized = true;
          _isLoading = false;
        });
      }
    } catch (e) {
      // Fallback if WebView2 is missing
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Called once the mobile WebView finishes loading – we can now safely inject
  /// JS to poll and control the `<video>` element.
  void _initMobileSyncIfPending() {
    if (_pendingInitCtx == null || _pendingInitState == null || _pendingInitUrl == null) return;
    if (_syncEngine != null) return; // already created
    _ensureSyncInitialized(_pendingInitCtx!, _pendingInitState!, _pendingInitUrl!);
    _pendingInitCtx = null;
    _pendingInitState = null;
    _pendingInitUrl = null;
  }

  static const _playerCss = '''
    (function() {
      const s = document.createElement('style');
      s.innerHTML = \`body,html{background:#000!important;margin:0!important;padding:0!important;
        width:100%!important;height:100%!important;overflow:hidden!important}
        iframe{border:none!important;width:100%!important;height:100%!important;
        position:absolute!important;top:0!important;left:0!important}\`;
      document.head.appendChild(s);
      
      // Block popups and redirects
      window.open = function() { return null; };
      window.alert = function() {};
      window.confirm = function() { return false; };
      try { Object.freeze(window.location); } catch(e) {}
      
      // Periodic cleanup of injected ad iframes
      setInterval(function() {
        try {
          var adSelectors = ['div[style*="z-index: 9999"]', 'a[target="_blank"]'];
          adSelectors.forEach(function(sel) {
            document.querySelectorAll(sel).forEach(function(el) { if (el.tagName !== 'IFRAME') el.remove(); });
          });
        } catch(e) {}
      }, 3000);
    })();
  ''';

  static const _mobileSyncBridgeJs = '''
    (function() {
      if (window.__watchySyncInstalled) return;
      window.__watchySyncInstalled = true;
      window.addEventListener('message', function(e) {
        try {
          var data = e.data;
          if (typeof data === 'string') {
            data = JSON.parse(data);
          }
          if (data && data.type === 'PLAYER_EVENT' && data.data && window.WatchySync) {
            window.WatchySync.postMessage(JSON.stringify(data));
          }
        } catch(err) {}
      });
    })();
  ''';

  String _buildVideoUrl(WatchRoomActive state) {
    final room = state.room;
    if (kIsWeb) {
      if (room.contentType == 'anime') {
        return '${Config.vidlinkBaseUrl}/anime/${room.contentId}/${room.episode ?? 1}/${room.subOrDub ?? "sub"}?primaryColor=E50914&autoplay=true&fallback=true';
      } else if (room.contentType == 'movie') {
        return '${Config.vidlinkBaseUrl}/movie/${room.contentId}?primaryColor=E50914&autoplay=true';
      } else {
        return '${Config.vidlinkBaseUrl}/tv/${room.contentId}/${room.season ?? 1}/${room.episode ?? 1}?primaryColor=E50914&autoplay=true&nextbutton=true';
      }
    } else {
      if (room.contentType == 'anime') {
        return '${Config.vidlinkBaseUrl}/anime/${room.contentId}/${room.episode ?? 1}/${room.subOrDub ?? "sub"}?primaryColor=E50914&autoplay=true&fallback=true';
      } else if (room.contentType == 'movie') {
        return '${Config.vidlinkBaseUrl}/movie/${room.contentId}?primaryColor=E50914&autoplay=true';
      } else {
        return '${Config.vidlinkBaseUrl}/tv/${room.contentId}/${room.season ?? 1}/${room.episode ?? 1}?primaryColor=E50914&autoplay=true&nextbutton=true';
      }
    }
  }

  void _ensureSyncInitialized(BuildContext ctx, WatchRoomActive state, String baseUrl) {
    if (_syncEngine != null) return;
    final roomCubit = ctx.read<WatchRoomCubit>();

    SyncPlayer player;
    if (kIsWeb) {
      player = createWebSyncPlayer(baseUrl, roomKey: widget.roomId);
      _webSyncPlayer = player;
    } else {
      player = MobileSyncPlayer(
        controller: _webCtrl,
        buildUrl: ({required int startAtMs, required bool autoplay}) {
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
        },
      );
      _mobileSyncPlayer = player;
    }

    _syncEngine = PlaybackSyncEngine(
      player: player,
      localClientId: roomCubit.clientId,
      onBroadcastState: ({
        required bool isPlaying,
        int? positionMs,
        String reason = 'user',
      }) {
        return roomCubit.updatePlayback(
          isPlaying: isPlaying,
          positionMs: positionMs,
          reason: reason,
        );
      },
      onBufferingChanged: (buffering) => roomCubit.setBuffering(buffering),
      onRemoteApplied: ({
        required bool isPlaying,
        required int positionMs,
        required String updatedByUid,
        required String reason,
      }) {
        if (!mounted) return;
        final activeState = roomCubit.state;
        String triggerName = 'Someone';
        if (activeState is WatchRoomActive) {
          triggerName =
              activeState.room.members[updatedByUid]?.displayName ?? 'Someone';
        }
        final action = reason == 'seek'
            ? '⏩ Seek (${_formatMs(positionMs)})'
            : (isPlaying ? '▶ Play' : '⏸ Pause');
        _showSyncToast(triggerName, action, isPlaying);
      },
    );

    _reconnectSub?.cancel();
    _reconnectSub = roomCubit.onReconnected.listen((room) {
      debugPrint('[SYNC] applying resync after reconnect');
      _syncEngine?.onRoomState(room.playbackState, forceResync: true);
    });

    // Apply the initial fetched room state before the player starts.
    _syncEngine!.onRoomState(state.room.playbackState);
  }

  String _formatMs(int ms) {
    final totalSec = (ms / 1000).round();
    final m = (totalSec ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _showSyncToast(String triggerName, String action, bool isPlaying) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isPlaying ? Icons.play_arrow_rounded : Icons.pause_rounded,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              '$triggerName synced $action',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        backgroundColor: const Color(0xFFE50914),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      ),
    );
  }

  /// Called when the sync state changes from Firebase (another user triggered it).
  void _onSyncStateChanged(WatchRoomActive state) {
    _syncEngine?.onRoomState(state.room.playbackState);
  }

  /// Called when the local user taps Play/Pause sync.
  void _onLocalSyncTap(BuildContext ctx, WatchRoomActive state) {
    if (_syncEngine != null) {
      _syncEngine!.localTogglePlayPause();
      return;
    }
    // Fallback if engine isn't ready yet (shouldn't normally happen)
    final newIsPlaying = !state.room.playbackState.isPlaying;
    ctx.read<WatchRoomCubit>().updatePlayback(
          isPlaying: newIsPlaying,
          reason: newIsPlaying ? 'play' : 'pause',
        );
    _executePlayPause(newIsPlaying);
  }

  /// Execute the actual play/pause on the video player.
  void _executePlayPause(bool shouldPlay) {
    final command = shouldPlay ? 'play' : 'pause';
    final jsCode = '''
      (function() {
        var action = "\$command";
        // 1. Try top-level video
        var videos = document.querySelectorAll('video');
        for (var i = 0; i < videos.length; i++) {
          action === 'play' ? videos[i].play() : videos[i].pause();
        }
        // 2. Try inside iframes (same-origin)
        var frames = document.querySelectorAll('iframe');
        for (var j = 0; j < frames.length; j++) {
          try {
            var fv = frames[j].contentDocument.querySelectorAll('video');
            for (var k = 0; k < fv.length; k++) {
              action === 'play' ? fv[k].play() : fv[k].pause();
            }
            var nf = frames[j].contentDocument.querySelectorAll('iframe');
            for (var n = 0; n < nf.length; n++) {
              try {
                var nv = nf[n].contentDocument.querySelectorAll('video');
                for (var m = 0; m < nv.length; m++) {
                  action === 'play' ? nv[m].play() : nv[m].pause();
                }
              } catch(e) {}
            }
          } catch(e) {}
          // Also try postMessage to the iframe
          try {
            frames[j].contentWindow.postMessage(JSON.stringify({type: action}), '*');
            frames[j].contentWindow.postMessage(JSON.stringify({event: 'command', func: action === 'play' ? 'playVideo' : 'pauseVideo'}), '*');
          } catch(e) {}
        }
        // 3. Try clicking play/pause buttons
        var selectors = ['.jw-icon-playback', '.vjs-play-control', '.plyr__control--overlaid',
          '[aria-label="Play"]', '[aria-label="Pause"]', '.play-button', '.pause-button'];
        for (var s = 0; s < selectors.length; s++) {
          try {
            var btn = document.querySelector(selectors[s]);
            if (btn) { btn.click(); break; }
          } catch(e) {}
        }
      })();
    ''';

    if (kIsWeb) {
      // Web: send postMessage command to the wrapper iframe
      sendPlayerCommand(command);
    } else if (defaultTargetPlatform == TargetPlatform.windows) {
      if (_isWinWebInitialized) {
        _winWebCtrl.executeScript(jsCode);
      }
    } else if (!_isLoading) {
      // Mobile: directly control the video via JavaScript injection
      _webCtrl.runJavaScript(jsCode);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => WatchRoomCubit(
          roomDataSource: RoomRemoteDataSource(),
          chatDataSource: ChatRemoteDataSource(),
        )..listenToExistingRoom(widget.roomId)),
        BlocProvider(create: (_) => ChatCubit(
          chatDataSource: ChatRemoteDataSource(),
        )..listenToChat(widget.roomId)),
        BlocProvider(create: (_) => CallCubit()..initForRoom(widget.roomId)),
      ],
      child: BlocListener<CallCubit, CallState>(
        listenWhen: (prev, curr) => curr.error != null && curr.error != prev.error,
        listener: (ctx, callState) {
          ScaffoldMessenger.of(ctx).showSnackBar(
            SnackBar(
              content: Text(callState.error!),
              backgroundColor: const Color(0xFFE50914),
            ),
          );
        },
        child: BlocConsumer<WatchRoomCubit, WatchRoomState>(
        listener: (ctx, state) {
          if (state is WatchRoomClosed) {
            ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
              content: Text(state.reason),
              backgroundColor: const Color(0xFFE50914),
            ));
            ctx.pop();
          }
          // React to sync changes from other users
          if (state is WatchRoomActive) {
            _onSyncStateChanged(state);
          }
        },
        builder: (ctx, state) {
          if (state is WatchRoomActive) {
            final url = _buildVideoUrl(state);
            if (kIsWeb) {
              _ensureSyncInitialized(ctx, state, url);
            } else {
              // On mobile, store the pending state so the sync engine is
              // initialised once the WebView has loaded the page (onPageFinished).
              _pendingInitState = state;
              _pendingInitUrl = url;
              _pendingInitCtx = ctx;
            }
            // Init WebView once we have room data
            if (_isLoading) {
              _initWebView(url);
            }
            final bufferingUsers =
                state.room.bufferingMembers(exceptUid: AuthService.currentUid);

            return PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, _) async {
                if (didPop) return;
                final leave = await _showLeaveDialog(ctx);
                if (leave == true && ctx.mounted) {
                  ctx.read<WatchRoomCubit>().leaveRoom();
                }
              },
              child: Scaffold(
                backgroundColor: Colors.black,
                body: SafeArea(
                  child: Stack(children: [
                    // Player
                    Column(children: [
                      Expanded(
                        child: kIsWeb 
                          ? (_webSyncPlayer != null
                              ? buildSyncWebPlayerWidget(_webSyncPlayer!)
                              : buildWebPlayer(url))
                          : defaultTargetPlatform == TargetPlatform.windows
                              ? _isWinWebInitialized
                                  ? win_web.Webview(_winWebCtrl)
                                  : const Center(child: Padding(
                                      padding: EdgeInsets.all(16.0),
                                      child: Text('WebView2 runtime is missing or failed to initialize.\\nVideo playback is not supported.\\nYou can still use chat and voice/video calling!', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
                                    ))
                              : WebViewWidget(controller: _webCtrl),
                      ),
                      _buildBottomBar(ctx, state, isDark),
                    ]),

                    // Loading
                    if (_isLoading)
                      const Center(child: CircularProgressIndicator(color: Colors.white)),

                    // Room code banner
                    if (_showRoomCode)
                      _buildRoomCodeBanner(ctx, state),

                    // Disconnect overlay
                    if (state.partnerDisconnected)
                      PointerInterceptor(
                        child: DisconnectOverlay(
                          message: state.disconnectMessage ?? 'Partner disconnected...',
                          onContinueAlone: () => ctx.read<WatchRoomCubit>().reconnect(),
                        ),
                      ),

                    // Buffering indicator ("Waiting for X...")
                    if (bufferingUsers.isNotEmpty)
                      Positioned(
                        bottom: 72,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.85),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                  color: Colors.amber.withOpacity(0.6)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.amber,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Waiting for ${bufferingUsers.map((m) => m.displayName).join(', ')}...',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                    // Chat panel (positioned above the bottom bar so the Chat toggle
                    // button remains accessible too)
                    if (_chatVisible)
                      Positioned(
                        bottom: 58,
                        left: 0,
                        right: 0,
                        height: MediaQuery.of(ctx).size.height * 0.45,
                        child: ChatPanel(
                          roomId: widget.roomId,
                          onClose: () => setState(() => _chatVisible = false),
                        ),
                      ),
                      
                    // Call Controls
                    CallControls(roomId: widget.roomId),


                  ]),
                ),
              ),
            );
          }

          // Loading / Error states
          return Scaffold(
            backgroundColor: Colors.black,
            body: Center(child: state is WatchRoomError
              ? Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.error_outline, color: Color(0xFFE50914), size: 48),
                  const SizedBox(height: 16),
                  Text(state.message, style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () => ctx.pop(),
                    child: const Text('Go Back'),
                  ),
                ])
              : const CircularProgressIndicator(color: Color(0xFFE50914)),
            ),
          );
        },
      ),
      ),
    );
  }

  Widget _buildBottomBar(BuildContext ctx, WatchRoomActive state, bool isDark) {
    final room = state.room;
    final onlineCount = room.onlineCount;
    final isPlaying = room.playbackState.isPlaying;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1C1C) : Colors.grey[100],
        border: Border(top: BorderSide(
          color: Colors.white.withOpacity(0.08),
        )),
      ),
      child: Row(children: [
        // Online indicator
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.green.withOpacity(0.15),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 8, height: 8,
              decoration: const BoxDecoration(
                shape: BoxShape.circle, color: Colors.green),
            ),
            const SizedBox(width: 6),
            Text('$onlineCount online',
              style: const TextStyle(color: Colors.green, fontSize: 12, fontWeight: FontWeight.w600)),
          ]),
        ),
        const Spacer(),

        // ── Sync Play/Pause button ──
        InkWell(
          onTap: () => _onLocalSyncTap(ctx, state),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFE50914).withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE50914).withOpacity(0.5)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(
                isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: const Color(0xFFE50914),
                size: 20,
              ),
              const SizedBox(width: 4),
              Text(
                isPlaying ? 'Pause' : 'Play',
                style: const TextStyle(
                  color: Color(0xFFE50914),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 2),
              const Icon(Icons.sync, color: Color(0xFFE50914), size: 14),
            ]),
          ),
        ),
        const SizedBox(width: 8),

        // Chat button
        _barButton(Icons.chat_bubble_outline, 'Chat', () {
          setState(() => _chatVisible = !_chatVisible);
        }),
        const SizedBox(width: 8),

        // Voice call
        BlocBuilder<CallCubit, CallState>(builder: (ctx, callState) {
          return _barButton(
            callState.isActive ? Icons.call_end : Icons.call,
            callState.isActive ? 'End' : 'Voice',
            () {
              if (callState.isActive) {
                ctx.read<CallCubit>().endCall();
              } else {
                ctx.read<CallCubit>().startVoiceCall(widget.roomId);
              }
            },
            color: callState.isActive ? Colors.red : null,
          );
        }),
        const SizedBox(width: 8),

        // Video call
        BlocBuilder<CallCubit, CallState>(builder: (ctx, callState) {
          return _barButton(
            Icons.videocam_outlined, 'Video',
            () => ctx.read<CallCubit>().startVideoCall(widget.roomId),
          );
        }),
        const SizedBox(width: 8),

        // Leave
        _barButton(Icons.exit_to_app, 'Leave', () async {
          final leave = await _showLeaveDialog(ctx);
          if (leave == true && ctx.mounted) {
            ctx.read<WatchRoomCubit>().leaveRoom();
          }
        }, color: const Color(0xFFE50914)),
      ]),
    );
  }

  Widget _barButton(IconData icon, String label, VoidCallback onTap, {Color? color}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: color ?? Colors.white70, size: 22),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(color: color ?? Colors.white54, fontSize: 10)),
        ]),
      ),
    );
  }

  Widget _buildRoomCodeBanner(BuildContext ctx, WatchRoomActive state) {
    return Positioned(
      top: 8, left: 16, right: 16,
      child: PointerInterceptor(
        child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF1C1C1C).withOpacity(0.95),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE50914).withOpacity(0.4)),
        ),
        child: Row(children: [
          const Icon(Icons.share, color: Color(0xFFE50914), size: 20),
          const SizedBox(width: 10),
          Text('Room: ', style: TextStyle(color: Colors.white70, fontSize: 13)),
          Text(state.room.roomCode,
            style: const TextStyle(color: Colors.white, fontSize: 16,
              fontWeight: FontWeight.bold, letterSpacing: 4)),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.copy, color: Colors.white54, size: 18),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: state.room.roomCode));
              ScaffoldMessenger.of(ctx).showSnackBar(
                const SnackBar(content: Text('Room code copied!'), duration: Duration(seconds: 1)),
              );
            },
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.share_outlined, color: Colors.white54, size: 18),
            onPressed: () => Share.share(
              'Join my Watchy room! Code: ${state.room.roomCode}'),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.close, color: Colors.white54, size: 18),
            onPressed: () => setState(() => _showRoomCode = false),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ]),
      ),
      ),
    );
  }

  Future<bool?> _showLeaveDialog(BuildContext ctx) {
    return showDialog<bool>(
      context: ctx,
      builder: (c) => AlertDialog(
        title: Text('leave_room'.tr()),
        content: Text('leave_room_confirm'.tr()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text('cancel'.tr())),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text('leave'.tr(), style: const TextStyle(color: Color(0xFFE50914))),
          ),
        ],
      ),
    );
  }
}
