// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';

final Set<String> _registeredTrailerViews = {};

/// Renders a direct YouTube iframe (without a blob: wrapper) so the browser
/// sends a valid Referer/Origin header and avoids YouTube Error 153.
Widget buildTrailerWebPlayer(String embedUrl) {
  final viewId = 'trailer-${embedUrl.hashCode}';

  if (!_registeredTrailerViews.contains(viewId)) {
    _registeredTrailerViews.add(viewId);

    ui_web.platformViewRegistry.registerViewFactory(viewId, (int id) {
      final iframe = html.IFrameElement()
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.border = 'none'
        ..allowFullscreen = true
        ..allow =
            'accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share'
        ..referrerPolicy = 'strict-origin-when-cross-origin'
        ..src = embedUrl;
      return iframe;
    });
  }

  return HtmlElementView(viewType: viewId);
}
