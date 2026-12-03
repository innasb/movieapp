import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';
import '../../core/theme/app_theme.dart';
import 'trailer_web_player.dart';

/// A sleek frosted-glass circular play button overlaid on the center of the
/// detail backdrop/poster image to launch the trailer.
class TrailerBackdropButton extends StatelessWidget {
  final String trailerKey;
  final String title;

  const TrailerBackdropButton({
    super.key,
    required this.trailerKey,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'watch_trailer'.tr(),
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Material(
            color: Colors.black.withValues(alpha: 0.45),
            shape: CircleBorder(
              side: BorderSide(
                color: Colors.white.withValues(alpha: 0.35),
                width: 1.5,
              ),
            ),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => showTrailerDialog(
                context,
                trailerKey: trailerKey,
                title: title,
              ),
              child: const SizedBox(
                width: 64,
                height: 64,
                child: Center(
                  child: Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 36,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows a sleek 16:9 trailer modal dialog for the given YouTube [trailerKey].
Future<void> showTrailerDialog(
  BuildContext context, {
  required String trailerKey,
  required String title,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.85),
    builder: (_) => _TrailerDialog(trailerKey: trailerKey, title: title),
  );
}

class _TrailerDialog extends StatefulWidget {
  final String trailerKey;
  final String title;

  const _TrailerDialog({required this.trailerKey, required this.title});

  @override
  State<_TrailerDialog> createState() => _TrailerDialogState();
}

class _TrailerDialogState extends State<_TrailerDialog> {
  WebViewController? _controller;
  bool _isLoading = true;
  late final String _embedUrl;

  static const _allowedHosts = [
    'youtube.com',
    'youtube-nocookie.com',
    'youtu.be',
    'googlevideo.com',
    'ytimg.com',
  ];

  bool _isAllowedUrl(String url) {
    try {
      final uri = Uri.parse(url);
      if (['about', 'javascript', 'data', 'blob'].contains(uri.scheme)) {
        return true;
      }
      final host = uri.host.toLowerCase();
      return _allowedHosts.any(
        (allowed) => host == allowed || host.endsWith('.$allowed'),
      );
    } catch (_) {
      return false;
    }
  }

  @override
  void initState() {
    super.initState();
    _embedUrl =
        'https://www.youtube.com/embed/${widget.trailerKey}?autoplay=1&rel=0&playsinline=1';

    if (!kIsWeb && WebViewPlatform.instance != null) {
      late final PlatformWebViewControllerCreationParams params;
      if (WebViewPlatform.instance is WebKitWebViewPlatform) {
        params = WebKitWebViewControllerCreationParams(
          allowsInlineMediaPlayback: true,
          mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
        );
      } else {
        params = const PlatformWebViewControllerCreationParams();
      }

      final ctrl = WebViewController.fromPlatformCreationParams(params);
      _controller = ctrl;

      if (ctrl.platform is AndroidWebViewController) {
        (ctrl.platform as AndroidWebViewController)
            .setMediaPlaybackRequiresUserGesture(false);
      }

      ctrl.setJavaScriptMode(JavaScriptMode.unrestricted);
      ctrl.setBackgroundColor(Colors.black);
      ctrl.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            if (_isAllowedUrl(request.url)) {
              return NavigationDecision.navigate;
            }
            return NavigationDecision.prevent;
          },
          onPageFinished: (_) {
            if (_isLoading && mounted) {
              setState(() => _isLoading = false);
            }
          },
        ),
      );
      ctrl.loadHtmlString(
        '''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <style>
    * { margin: 0; padding: 0; box-sizing: border-box; }
    html, body { width: 100%; height: 100%; background: #000; overflow: hidden; }
    iframe { width: 100%; height: 100%; border: none; }
  </style>
</head>
<body>
  <iframe
    src="$_embedUrl"
    allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share"
    referrerpolicy="strict-origin-when-cross-origin"
    allowfullscreen>
  </iframe>
</body>
</html>
''',
        baseUrl: 'https://www.youtube.com',
      );
    } else {
      _isLoading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final accentColor = isDark ? AppTheme.goldLight : AppTheme.lightPrimary;
    final surfaceColor = isDark ? const Color(0xFF181818) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black87;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: Container(
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : AppTheme.lightOutlineVariant,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.5),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'trailer'.tr().toUpperCase(),
                        style: TextStyle(
                          color: accentColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: textColor,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(
                        Icons.close_rounded,
                        color: textColor.withValues(alpha: 0.75),
                      ),
                      tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                    ),
                  ],
                ),
              ),
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Container(
                  color: Colors.black,
                  child: Stack(
                    children: [
                      if (kIsWeb)
                        buildTrailerWebPlayer(_embedUrl)
                      else if (_controller != null)
                        WebViewWidget(controller: _controller!)
                      else
                        const Center(
                          child: Text(
                            'Trailer playback is not supported on this platform.',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ),
                      if (_isLoading)
                        Center(
                          child: CircularProgressIndicator(color: accentColor),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
