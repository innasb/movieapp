import 'dart:async';
import 'dart:convert';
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
import '../../core/theme/app_theme.dart';
import '../../core/utils/config.dart';
import '../../core/utils/auth_service.dart';
import '../../core/utils/ringtone.dart';
import '../../data/datasources/room_remote_data_source.dart';
import '../../data/datasources/chat_remote_data_source.dart';
import '../cubits/watch_room_cubit.dart';
import '../cubits/watch_room_state.dart';
import '../cubits/chat_cubit.dart';
import '../cubits/chat_state.dart';
import '../cubits/call_cubit.dart';
import '../cubits/call_state.dart';
import '../widgets/chat_panel.dart';
import '../widgets/call_controls.dart';
import '../widgets/disconnect_overlay.dart';
import '../widgets/floating_reactions_overlay.dart';
import '../widgets/mini_chat_overlay.dart';
import '../widgets/web_player.dart';
import '../sync/sync_player.dart';
import '../sync/mobile_sync_player.dart';
import '../sync/playback_sync_engine.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/watch_room.dart';

enum _LeaveAction { leave, close }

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
  bool _showReactionBar = false;
  bool _isFullscreen = false;
  bool _ignoringNextHide = false;
  DateTime? _lastFsEnterAt;
  bool _showRoomCode = true;
  int _unreadCount = 0;
  bool _chatInitialized = false;
  final Set<String> _seenMessageIds = {};

  // Sync tracking
  SyncPlayer? _webSyncPlayer;
  SyncPlayer? _mobileSyncPlayer;
  PlaybackSyncEngine? _syncEngine;
  StreamSubscription<WatchRoom>? _reconnectSub;
  StreamSubscription<bool>? _webFsSub;

  // Pending state to init sync engine once WebView page is loaded on mobile
  WatchRoomActive? _pendingInitState;
  String? _pendingInitUrl;
  BuildContext? _pendingInitCtx;

  @override
  void dispose() {
    if (_isFullscreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      exitWebFullscreen();
    }
    _webFsSub?.cancel();
    _reconnectSub?.cancel();
    _syncEngine?.dispose();
    _webSyncPlayer?.dispose();
    _mobileSyncPlayer?.dispose();
    super.dispose();
  }

  void _toggleFullscreen() {
    setState(() => _isFullscreen = !_isFullscreen);
    SystemChrome.setEnabledSystemUIMode(
      _isFullscreen ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
  }

  static const _allowedHosts = [
    'vidlink.pro',
    'vidplay.online',
    'vidplay.site',
    'dokicloud.one',
    'rabbitstream.net',
    'megacloud.tv',
    'rapid-cloud.co',
    'multiembed.mov',
    'embedsu.com',
  ];

  bool _isAllowedUrl(String url) {
    try {
      final uri = Uri.parse(url);
      if (['about', 'javascript', 'data', 'blob'].contains(uri.scheme))
        return true;
      return _allowedHosts.any(
        (h) => uri.host == h || uri.host.endsWith('.$h'),
      );
    } catch (_) {
      return false;
    }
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
      final androidCtrl = _webCtrl.platform as AndroidWebViewController;
      androidCtrl.setMediaPlaybackRequiresUserGesture(false);
      androidCtrl.setCustomWidgetCallbacks(
        onShowCustomWidget: (Widget customView, OnHideCustomWidgetCallback cb) {
          if (!mounted) return;
          // Dismiss the native SurfaceView fullscreen after it finishes
          // attaching so the inline WebView expands edge-to-edge and Flutter
          // overlays (floating chat & reactions) stay visible on top.
          _ignoringNextHide = true;
          _lastFsEnterAt = DateTime.now();
          Future.delayed(const Duration(milliseconds: 50), cb);
          setState(() => _isFullscreen = !_isFullscreen);
          SystemChrome.setEnabledSystemUIMode(
            _isFullscreen
                ? SystemUiMode.immersiveSticky
                : SystemUiMode.edgeToEdge,
          );
        },
        onHideCustomWidget: () {
          if (_ignoringNextHide ||
              (_lastFsEnterAt != null &&
                  DateTime.now().difference(_lastFsEnterAt!).inMilliseconds <
                      800)) {
            _ignoringNextHide = false;
            return;
          }
          if (!mounted) return;
          setState(() => _isFullscreen = false);
          SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
        },
      );
    }

    _webCtrl.setJavaScriptMode(JavaScriptMode.unrestricted);
    _webCtrl.setBackgroundColor(Colors.black);
    _webCtrl.addJavaScriptChannel(
      'WatchySync',
      onMessageReceived: (msg) {
        try {
          final decoded = jsonDecode(msg.message);
          if (decoded is Map && decoded['type'] == 'FULLSCREEN') {
            final active = decoded['active'] == true;
            if (!active &&
                _lastFsEnterAt != null &&
                DateTime.now().difference(_lastFsEnterAt!).inMilliseconds <
                    800) {
              return;
            }
            if (mounted && _isFullscreen != active) {
              if (active) _lastFsEnterAt = DateTime.now();
              setState(() => _isFullscreen = active);
              SystemChrome.setEnabledSystemUIMode(
                active ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
              );
            }
            return;
          }
        } catch (_) {}
        final p = _mobileSyncPlayer;
        if (p is MobileSyncPlayer) {
          p.handleJsMessage(msg.message);
        }
      },
    );
    _webCtrl.setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: (req) {
          if (_isAllowedUrl(req.url)) {
            if (req.isMainFrame && !_isAllowedUrl(req.url))
              return NavigationDecision.prevent; // Redundant but explicit
            return NavigationDecision.navigate;
          }

          debugPrint('⛔ Blocked ad navigation: \${req.url}');
          return NavigationDecision.prevent;
        },
        onPageFinished: (_) {
          _webCtrl.runJavaScript(_playerCss).catchError((_) {});
          _webCtrl.runJavaScript(_mobileSyncBridgeJs).catchError((_) {});
          if (_isLoading && mounted) setState(() => _isLoading = false);
          // Now that the WebView has a page loaded, init the sync engine
          _initMobileSyncIfPending();
        },
      ),
    );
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
    if (_pendingInitCtx == null ||
        _pendingInitState == null ||
        _pendingInitUrl == null)
      return;
    if (_syncEngine != null) return; // already created
    _ensureSyncInitialized(
      _pendingInitCtx!,
      _pendingInitState!,
      _pendingInitUrl!,
    );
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
      function notifyFs() {
        try {
          var isFs = !!(document.fullscreenElement || document.webkitFullscreenElement);
          if (window.WatchySync) {
            window.WatchySync.postMessage(JSON.stringify({type: 'FULLSCREEN', active: isFs}));
          }
        } catch(e) {}
      }
      document.addEventListener('fullscreenchange', notifyFs);
      document.addEventListener('webkitfullscreenchange', notifyFs);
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
    if (room.contentType == 'movie') {
      return '${Config.vidlinkBaseUrl}/movie/${room.contentId}?primaryColor=E50914&autoplay=true';
    } else {
      return '${Config.vidlinkBaseUrl}/tv/${room.contentId}/${room.season ?? 1}/${room.episode ?? 1}?primaryColor=E50914&autoplay=true&nextbutton=true';
    }
  }

  void _ensureSyncInitialized(
    BuildContext ctx,
    WatchRoomActive state,
    String baseUrl,
  ) {
    if (_syncEngine != null) return;
    final roomCubit = ctx.read<WatchRoomCubit>();

    SyncPlayer player;
    if (kIsWeb) {
      player = createWebSyncPlayer(baseUrl, roomKey: widget.roomId);
      _webSyncPlayer = player;
      _webFsSub?.cancel();
      _webFsSub = watchWebFullscreenChanges(player).listen((fs) {
        if (mounted && _isFullscreen != fs) {
          setState(() => _isFullscreen = fs);
        }
      });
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
      onBroadcastState:
          ({required bool isPlaying, int? positionMs, String reason = 'user'}) {
            return roomCubit.updatePlayback(
              isPlaying: isPlaying,
              positionMs: positionMs,
              reason: reason,
            );
          },
      onBufferingChanged: (buffering) => roomCubit.setBuffering(buffering),
    );

    _reconnectSub?.cancel();
    _reconnectSub = roomCubit.onReconnected.listen((room) {
      debugPrint('[SYNC] applying resync after reconnect');
      _syncEngine?.onRoomState(room.playbackState, forceResync: true);
    });

    // Apply the initial fetched room state before the player starts.
    _syncEngine!.onRoomState(state.room.playbackState);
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
        BlocProvider(
          create: (_) => WatchRoomCubit(
            roomDataSource: RoomRemoteDataSource(),
            chatDataSource: ChatRemoteDataSource(),
          )..listenToExistingRoom(widget.roomId),
        ),
        BlocProvider(
          create: (_) =>
              ChatCubit(chatDataSource: ChatRemoteDataSource())
                ..listenToChat(widget.roomId),
        ),
        BlocProvider(create: (_) => CallCubit()..initForRoom(widget.roomId)),
      ],
      child: MultiBlocListener(
        listeners: [
          BlocListener<CallCubit, CallState>(
            listenWhen: (prev, curr) =>
                curr.error != null && curr.error != prev.error,
            listener: (ctx, callState) {
              ScaffoldMessenger.of(ctx).showSnackBar(
                SnackBar(
                  content: Text(callState.error!),
                  backgroundColor: AppTheme.accent(ctx),
                ),
              );
            },
          ),
          BlocListener<ChatCubit, ChatState>(
            listener: (ctx, chatState) {
              if (chatState is! ChatLoaded) return;
              if (!_chatInitialized) {
                _chatInitialized = true;
                for (final m in chatState.messages) {
                  _seenMessageIds.add(m.id);
                }
                return;
              }
              final myUid = AuthService.currentUid;
              int newIncoming = 0;
              for (final m in chatState.messages) {
                if (_seenMessageIds.add(m.id) &&
                    !m.isSystem &&
                    m.senderUid != myUid) {
                  newIncoming++;
                }
              }
              if (newIncoming > 0 && !_chatVisible) {
                setState(() => _unreadCount += newIncoming);
                playMessageSound();
                HapticFeedback.lightImpact().catchError((_) {});
              }
            },
          ),
        ],
        child: BlocConsumer<WatchRoomCubit, WatchRoomState>(
          listener: (ctx, state) {
            if (state is WatchRoomClosed) {
              ScaffoldMessenger.of(ctx).showSnackBar(
                SnackBar(
                  content: Text(state.reason),
                  backgroundColor: AppTheme.accent(ctx),
                ),
              );
              if (ctx.canPop()) {
                ctx.pop();
              } else {
                ctx.go('/');
              }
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
              final bufferingUsers = state.room.bufferingMembers(
                exceptUid: AuthService.currentUid,
              );

              return PopScope(
                canPop: false,
                onPopInvokedWithResult: (didPop, _) async {
                  if (didPop) return;
                  await _handleLeaveTap(ctx);
                },
                child: Scaffold(
                  backgroundColor: Colors.black,
                  body: SafeArea(
                    top: !_isFullscreen,
                    bottom: !_isFullscreen,
                    left: !_isFullscreen,
                    right: !_isFullscreen,
                    child: Stack(
                      children: [
                        // Player
                        Column(
                          children: [
                            Expanded(
                              child: kIsWeb
                                  ? (_webSyncPlayer != null
                                        ? buildSyncWebPlayerWidget(
                                            _webSyncPlayer!,
                                          )
                                        : buildWebPlayer(url))
                                  : defaultTargetPlatform ==
                                        TargetPlatform.windows
                                  ? _isWinWebInitialized
                                        ? win_web.Webview(_winWebCtrl)
                                        : const Center(
                                            child: Padding(
                                              padding: EdgeInsets.all(16.0),
                                              child: Text(
                                                'WebView2 runtime is missing or failed to initialize.\\nVideo playback is not supported.\\nYou can still use chat and voice/video calling!',
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  color: Colors.white70,
                                                ),
                                              ),
                                            ),
                                          )
                                  : WebViewWidget(controller: _webCtrl),
                            ),
                            if (!_isFullscreen)
                              _buildBottomBar(ctx, state, isDark),
                          ],
                        ),

                        // Loading
                        if (_isLoading)
                          const Center(
                            child: CircularProgressIndicator(
                              color: Colors.white,
                            ),
                          ),

                        // Room code banner
                        if (_showRoomCode && !_isFullscreen)
                          _buildRoomCodeBanner(ctx, state),

                        // Disconnect overlay
                        if (state.partnerDisconnected)
                          Positioned.fill(
                            child: PointerInterceptor(
                              child: DisconnectOverlay(
                                message:
                                    state.disconnectMessage ??
                                    'Partner disconnected...',
                                onContinueAlone: () => ctx
                                    .read<WatchRoomCubit>()
                                    .continueWatchingAlone(),
                              ),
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
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.85),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.amber.withOpacity(0.6),
                                  ),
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

                        // Live Floating Emoji Reactions Overlay
                        Positioned.fill(
                          child: FloatingReactionsOverlay(
                            reactions: ctx
                                .read<WatchRoomCubit>()
                                .onLiveReaction,
                          ),
                        ),

                        // Auto-fade Mini Chat Overlay (visible in normal AND fullscreen modes)
                        if (!_chatVisible)
                          Positioned(
                            bottom: _isFullscreen
                                ? 18
                                : (_showReactionBar ? 116 : 66),
                            left: 12,
                            child: BlocBuilder<ChatCubit, ChatState>(
                              builder: (_, chatState) {
                                final msgs = chatState is ChatLoaded
                                    ? chatState.messages
                                    : const <ChatMessage>[];
                                return MiniChatOverlay(
                                  messages: msgs,
                                  onTapOpenChat: () => setState(() {
                                    _chatVisible = true;
                                    _unreadCount = 0;
                                  }),
                                );
                              },
                            ),
                          ),

                        // Quick Live Reaction Bar
                        if (_showReactionBar && !_chatVisible)
                          Positioned(
                            bottom: _isFullscreen ? 68 : 66,
                            right: 12,
                            child: PointerInterceptor(
                              child: _buildLiveReactionBar(ctx),
                            ),
                          ),

                        // Fullscreen floating mini controls (React / Chat / Exit)
                        if (_isFullscreen && !_chatVisible)
                          Positioned(
                            bottom: 16,
                            right: 16,
                            child: PointerInterceptor(
                              child: _buildFullscreenPill(ctx),
                            ),
                          ),

                        // Chat panel (positioned above the bottom bar so the Chat toggle
                        // button remains accessible too)
                        if (_chatVisible)
                          Positioned(
                            bottom: _isFullscreen ? 0 : 58,
                            left: 0,
                            right: 0,
                            height:
                                MediaQuery.of(ctx).size.height *
                                (_isFullscreen ? 0.55 : 0.45),
                            child: ChatPanel(
                              roomId: widget.roomId,
                              onClose: () =>
                                  setState(() => _chatVisible = false),
                            ),
                          ),

                        // Call Controls
                        CallControls(roomId: widget.roomId),
                      ],
                    ),
                  ),
                ),
              );
            }

            // Loading / Error states
            final accent = AppTheme.accent(ctx);
            final textPrimary = AppTheme.textPrimary(ctx);
            return Scaffold(
              backgroundColor: AppTheme.canvas(ctx),
              body: Center(
                child: state is WatchRoomError
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.error_outline, color: accent, size: 48),
                          const SizedBox(height: 16),
                          Text(
                            state.message,
                            style: AppTheme.font(
                              color: textPrimary,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 24),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: AppTheme.onAccent(ctx),
                            ),
                            onPressed: () => ctx.pop(),
                            child: const Text('Go Back'),
                          ),
                        ],
                      )
                    : CircularProgressIndicator(color: accent),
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
    final accent = AppTheme.accent(ctx);
    final barBg = isDark ? const Color(0xFF1C1C1C) : AppTheme.lightCanvas;
    final borderColor = AppTheme.border(ctx);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: barBg,
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: Row(
        children: [
          // Online indicator
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.green,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$onlineCount in room',
                  style: AppTheme.font(
                    color: isDark ? Colors.greenAccent : Colors.green[800]!,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),

          // Live Reaction toggle
          _barButton(
            ctx,
            Icons.add_reaction_outlined,
            'React',
            () => setState(() => _showReactionBar = !_showReactionBar),
            color: _showReactionBar ? accent : null,
          ),
          const SizedBox(width: 4),

          // Chat button
          _barButton(
            ctx,
            _chatVisible ? Icons.chat_bubble : Icons.chat_bubble_outline,
            'Chat',
            () => setState(() {
              _chatVisible = !_chatVisible;
              if (_chatVisible) {
                _unreadCount = 0;
                _showReactionBar = false;
              }
            }),
            color: _chatVisible ? accent : null,
            badgeCount: _chatVisible ? 0 : _unreadCount,
          ),
          const SizedBox(width: 4),

          // Voice call
          BlocBuilder<CallCubit, CallState>(
            builder: (ctx, callState) {
              return _barButton(
                ctx,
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
            },
          ),
          const SizedBox(width: 8),

          // Video call
          BlocBuilder<CallCubit, CallState>(
            builder: (ctx, callState) {
              return _barButton(
                ctx,
                Icons.videocam_outlined,
                'Video',
                () => ctx.read<CallCubit>().startVideoCall(widget.roomId),
              );
            },
          ),
          const SizedBox(width: 8),

          // Leave
          _barButton(ctx, Icons.exit_to_app, 'Leave', () async {
            await _handleLeaveTap(ctx);
          }, color: accent),
        ],
      ),
    );
  }

  Widget _barButton(
    BuildContext ctx,
    IconData icon,
    String label,
    VoidCallback onTap, {
    Color? color,
    int badgeCount = 0,
  }) {
    final iconColor = color ?? AppTheme.textPrimary(ctx);
    final labelColor = color ?? AppTheme.textSecondary(ctx);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, color: iconColor, size: 22),
                if (badgeCount > 0)
                  Positioned(
                    top: -4,
                    right: -8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.redAccent,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AppTheme.canvas(ctx),
                          width: 1.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        badgeCount > 9 ? '9+' : '$badgeCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: AppTheme.font(
                color: labelColor,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFullscreenPill(BuildContext ctx) {
    final accent = AppTheme.accent(ctx);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.70),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(
              Icons.add_reaction_outlined,
              color: _showReactionBar ? accent : Colors.white,
              size: 20,
            ),
            tooltip: 'React',
            visualDensity: VisualDensity.compact,
            onPressed: () =>
                setState(() => _showReactionBar = !_showReactionBar),
          ),
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                icon: const Icon(
                  Icons.chat_bubble_outline,
                  color: Colors.white,
                  size: 20,
                ),
                tooltip: 'Chat',
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() {
                  _chatVisible = true;
                  _unreadCount = 0;
                  _showReactionBar = false;
                }),
              ),
              if (_unreadCount > 0)
                Positioned(
                  top: 4,
                  right: 4,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: const BoxDecoration(
                      color: Colors.redAccent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
          IconButton(
            icon: const Icon(
              Icons.fullscreen_exit,
              color: Colors.white,
              size: 22,
            ),
            tooltip: 'Exit Fullscreen',
            visualDensity: VisualDensity.compact,
            onPressed: () {
              exitWebFullscreen();
              if (_isFullscreen) _toggleFullscreen();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLiveReactionBar(BuildContext ctx) {
    const emojis = ['😂', '😱', '❤️', '🔥', '😭', '🍿'];
    final isDark = AppTheme.isDark(ctx);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xEE1A1A1E) : const Color(0xFAFAF7F0),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.border(ctx)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: emojis.map((emoji) {
          return InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () {
              ctx.read<WatchRoomCubit>().sendLiveReaction(emoji);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Text(emoji, style: const TextStyle(fontSize: 22)),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildRoomCodeBanner(BuildContext ctx, WatchRoomActive state) {
    final isDark = AppTheme.isDark(ctx);
    final accent = AppTheme.accent(ctx);
    final textPrimary = AppTheme.textPrimary(ctx);
    final textSecondary = AppTheme.textSecondary(ctx);
    final bannerBg = isDark
        ? const Color(0xFF1C1C1C).withValues(alpha: 0.95)
        : const Color(0xFFFAF7F0).withValues(alpha: 0.96);

    return Positioned(
      top: 8,
      left: 16,
      right: 16,
      child: PointerInterceptor(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: bannerBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: accent.withValues(alpha: 0.4)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Icon(Icons.share, color: accent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Room: ',
                        style: AppTheme.font(
                          color: textSecondary,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        state.room.roomCode,
                        style: AppTheme.font(
                          color: textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: Icon(Icons.copy, color: textSecondary, size: 18),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: state.room.roomCode));
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                      content: Text('Room code copied!'),
                      duration: Duration(seconds: 1),
                    ),
                  );
                },
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(),
              ),
              const SizedBox(width: 6),
              IconButton(
                icon: Icon(
                  Icons.share_outlined,
                  color: textSecondary,
                  size: 18,
                ),
                onPressed: () => Share.share(
                  'Join my Watchy room! Code: ${state.room.roomCode}',
                ),
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(),
              ),
              const SizedBox(width: 6),
              IconButton(
                icon: Icon(Icons.close, color: textSecondary, size: 18),
                onPressed: () => setState(() => _showRoomCode = false),
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleLeaveTap(BuildContext ctx) async {
    final cubit = ctx.read<WatchRoomCubit>();
    final state = cubit.state;
    if (state is! WatchRoomActive) {
      cubit.leaveRoom();
      return;
    }

    final myUid = AuthService.currentUid;
    final otherOnlineMembers = state.room.members.values
        .where((m) => m.uid != myUid && m.isOnline)
        .toList();
    final isLastOnlineUser = otherOnlineMembers.isEmpty;
    final isMovieEnded = _syncEngine?.isEnded ?? false;

    if (isLastOnlineUser && isMovieEnded) {
      // Movie ended and this is the last user: close immediately without asking.
      cubit.leaveRoom(closeRoom: true);
      return;
    }

    if (isLastOnlineUser) {
      // Last user and movie has not ended: ask whether to close or just leave.
      final action = await _showLastUserLeaveDialog(ctx);
      if (!ctx.mounted || action == null) return;
      cubit.leaveRoom(closeRoom: action == _LeaveAction.close);
      return;
    }

    final leave = await _showLeaveDialog(ctx);
    if (leave == true && ctx.mounted) {
      cubit.leaveRoom(closeRoom: false);
    }
  }

  Future<_LeaveAction?> _showLastUserLeaveDialog(BuildContext ctx) {
    final accent = AppTheme.accent(ctx);
    return showDialog<_LeaveAction>(
      context: ctx,
      builder: (c) => PointerInterceptor(
        child: AlertDialog(
          title: Text('leave_room'.tr()),
          content: Text('last_user_leave_confirm'.tr()),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, null),
              child: Text('cancel'.tr()),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, _LeaveAction.leave),
              child: Text('just_leave'.tr()),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, _LeaveAction.close),
              child: Text('close_room'.tr(), style: TextStyle(color: accent)),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool?> _showLeaveDialog(BuildContext ctx) {
    final accent = AppTheme.accent(ctx);
    return showDialog<bool>(
      context: ctx,
      builder: (c) => PointerInterceptor(
        child: AlertDialog(
          title: Text('leave_room'.tr()),
          content: Text('leave_room_confirm'.tr()),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text('cancel'.tr()),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text('leave'.tr(), style: TextStyle(color: accent)),
            ),
          ],
        ),
      ),
    );
  }
}
