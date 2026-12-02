import 'dart:async';
import 'package:flutter/material.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import '../../domain/entities/chat_message.dart';
import 'animated_sticker.dart';

/// Translucent auto-fading mini chat bubbles shown over the video player
/// when the full chat panel is closed.
class MiniChatOverlay extends StatefulWidget {
  final List<ChatMessage> messages;
  final VoidCallback onTapOpenChat;

  const MiniChatOverlay({
    super.key,
    required this.messages,
    required this.onTapOpenChat,
  });

  @override
  State<MiniChatOverlay> createState() => _MiniChatOverlayState();
}

class _MiniChatOverlayState extends State<MiniChatOverlay> {
  final List<_MiniEntry> _visible = [];
  final Set<String> _seenIds = {};
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _syncMessages();
  }

  @override
  void didUpdateWidget(covariant MiniChatOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncMessages();
  }

  void _syncMessages() {
    if (!_initialized) {
      _initialized = true;
      for (final m in widget.messages) {
        _seenIds.add(m.id);
      }
      return;
    }

    for (final m in widget.messages) {
      if (_seenIds.add(m.id) && !m.isSystem) {
        final timer = Timer(const Duration(seconds: 4), () {
          if (!mounted) return;
          setState(() => _visible.removeWhere((e) => e.message.id == m.id));
        });
        setState(() {
          _visible.add(_MiniEntry(message: m, timer: timer));
          if (_visible.length > 3) {
            _visible.first.timer.cancel();
            _visible.removeAt(0);
          }
        });
      }
    }
  }

  @override
  void dispose() {
    for (final e in _visible) {
      e.timer.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_visible.isEmpty) return const SizedBox.shrink();

    return PointerInterceptor(
      key: ValueKey('mini_chat_pi_${_visible.length}'),
      child: Material(
        color: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: _visible.map((entry) {
        final msg = entry.message;
        final sticker =
            msg.isSticker ? AnimatedStickerCatalog.findById(msg.stickerId) : null;

        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: GestureDetector(
            onTap: widget.onTapOpenChat,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 260),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.14),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: msg.isGif
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${msg.senderName}: ',
                                style: const TextStyle(
                                  color: Color(0xFFD4A843),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: Image.network(
                                  msg.gifUrl!,
                                  width: 44,
                                  height: 32,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const Text(
                                    'GIF',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )
                        : sticker != null
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${msg.senderName}: ',
                                style: const TextStyle(
                                  color: Color(0xFFD4A843),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Image.network(
                                sticker.gifUrl,
                                width: 22,
                                height: 22,
                                errorBuilder: (_, _, _) => Text(
                                  sticker.emoji,
                                  style: const TextStyle(fontSize: 14),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                sticker.label,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          )
                        : Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: '${msg.senderName}: ',
                                  style: const TextStyle(
                                    color: Color(0xFFD4A843),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                TextSpan(
                                  text: msg.text,
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ],
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
        ),
      ),
    );
  }
}

class _MiniEntry {
  final ChatMessage message;
  final Timer timer;

  const _MiniEntry({required this.message, required this.timer});
}
