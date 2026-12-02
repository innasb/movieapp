import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import '../../core/services/gif_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_service.dart';
import '../../domain/entities/chat_message.dart';
import '../cubits/chat_cubit.dart';
import '../cubits/chat_state.dart';
import 'animated_sticker.dart';

/// Slide-up chat panel for the Watch Together room with reactions,
/// reply/quote, typing indicator, and TikTok-style moving stickers.
class ChatPanel extends StatefulWidget {
  final String roomId;
  final VoidCallback onClose;

  const ChatPanel({super.key, required this.roomId, required this.onClose});

  @override
  State<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends State<ChatPanel> {
  static const List<String> _reactionEmojis = [
    '❤️',
    '😂',
    '🔥',
    '😱',
    '😭',
    '👏',
  ];

  final _msgController = TextEditingController();
  final _gifSearchController = TextEditingController();
  final _scrollController = ScrollController();
  final _inputFocusNode = FocusNode();

  ChatMessage? _replyingTo;
  bool _showStickerPicker = false;
  bool _gifStickersOnly = false;
  bool _gifLoading = false;
  String? _gifError;
  List<GifItem> _gifItems = const [];
  Timer? _gifSearchDebounce;
  int _lastMessageCount = 0;

  @override
  void dispose() {
    _gifSearchDebounce?.cancel();
    _msgController.dispose();
    _gifSearchController.dispose();
    _scrollController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadGifs({String? query}) async {
    if (!mounted) return;
    setState(() {
      _gifLoading = true;
      _gifError = null;
    });
    try {
      final q = (query ?? _gifSearchController.text).trim();
      final items = q.isEmpty
          ? await GifService.fetchTrending(stickersOnly: _gifStickersOnly)
          : await GifService.search(q, stickersOnly: _gifStickersOnly);
      if (!mounted) return;
      setState(() {
        _gifItems = items;
        _gifLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _gifItems = const [];
        _gifLoading = false;
        _gifError = 'Could not load GIFs';
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final accent = AppTheme.accent(context);
    final textPrimary = AppTheme.textPrimary(context);
    final textSecondary = AppTheme.textSecondary(context);
    final borderColor = AppTheme.border(context);
    final panelBg = isDark ? const Color(0xEE141414) : const Color(0xFAFAF7F0);
    final inputBg = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : AppTheme.lightSurfaceContainer;

    return PointerInterceptor(
      child: Material(
        color: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            color: panelBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border(top: BorderSide(color: borderColor)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.10),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxDrawerHeight =
                  (constraints.maxHeight - 135.0).clamp(90.0, 200.0);
              return Column(
                children: [
              // Header
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: borderColor)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.chat_bubble, color: accent, size: 20),
                    const SizedBox(width: 10),
                    Text(
                      'Chat',
                      style: AppTheme.font(
                        color: textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    PointerInterceptor(
                      child: IconButton(
                        onPressed: widget.onClose,
                        tooltip: 'Close chat',
                        icon: Icon(Icons.close, color: textSecondary, size: 20),
                        style: IconButton.styleFrom(
                          backgroundColor: isDark
                              ? Colors.white.withValues(alpha: 0.12)
                              : AppTheme.lightSurfaceContainer,
                          minimumSize: const Size(36, 36),
                          padding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Messages
              Expanded(
                child: BlocBuilder<ChatCubit, ChatState>(
                  builder: (ctx, state) {
                    if (state is ChatLoaded) {
                      if (state.messages.length != _lastMessageCount) {
                        _lastMessageCount = state.messages.length;
                        _scrollToBottom();
                      }
                      return Column(
                        children: [
                          Expanded(
                            child: state.messages.isEmpty
                                ? Center(
                                    child: Text(
                                      'No messages yet',
                                      style: AppTheme.font(
                                        color: textSecondary.withValues(
                                          alpha: 0.6,
                                        ),
                                        fontSize: 14,
                                      ),
                                    ),
                                  )
                                : ListView.builder(
                                    controller: _scrollController,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    itemCount: state.messages.length,
                                    itemBuilder: (_, i) =>
                                        _buildMessage(state.messages[i]),
                                  ),
                          ),
                          if (state.typingUsers.isNotEmpty)
                            _buildTypingIndicator(
                              state.typingUsers,
                              textSecondary,
                              accent,
                            ),
                        ],
                      );
                    }
                    if (state is ChatError) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.error_outline, color: accent, size: 32),
                              const SizedBox(height: 8),
                              Text(
                                state.message,
                                textAlign: TextAlign.center,
                                style: AppTheme.font(
                                  color: textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextButton(
                                onPressed: () => ctx
                                    .read<ChatCubit>()
                                    .listenToChat(widget.roomId),
                                child: Text(
                                  'Retry',
                                  style: AppTheme.font(
                                    color: accent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    return Center(
                      child: CircularProgressIndicator(
                        color: accent,
                        strokeWidth: 2,
                      ),
                    );
                  },
                ),
              ),

              // Quoted Reply Banner
              if (_replyingTo != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.10),
                    border: Border(
                      top: BorderSide(color: borderColor),
                      left: BorderSide(color: accent, width: 3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.reply, size: 16, color: accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Replying to ${_replyingTo!.senderName}',
                              style: AppTheme.font(
                                color: accent,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              _replyingTo!.isGif
                                  ? 'GIF'
                                  : _replyingTo!.isSticker
                                      ? 'Sticker: ${_replyingTo!.text}'
                                      : _replyingTo!.text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.font(
                                color: textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, size: 16, color: textSecondary),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => setState(() => _replyingTo = null),
                      ),
                    ],
                  ),
                ),

              // Input Row
              Container(
                padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: borderColor)),
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        _showStickerPicker
                            ? Icons.keyboard_alt_outlined
                            : Icons.emoji_emotions_outlined,
                        color: _showStickerPicker ? accent : textSecondary,
                        size: 22,
                      ),
                      tooltip: 'GIFs & Stickers',
                      onPressed: () {
                        setState(
                          () => _showStickerPicker = !_showStickerPicker,
                        );
                        if (_showStickerPicker) {
                          _inputFocusNode.unfocus();
                          if (_gifItems.isEmpty && !_gifLoading) {
                            _loadGifs();
                          }
                        } else {
                          _inputFocusNode.requestFocus();
                        }
                      },
                    ),
                    Expanded(
                      child: TextField(
                        controller: _msgController,
                        focusNode: _inputFocusNode,
                        textInputAction: TextInputAction.send,
                        style: AppTheme.font(color: textPrimary, fontSize: 14),
                        onTap: () {
                          if (_showStickerPicker) {
                            setState(() => _showStickerPicker = false);
                          }
                        },
                        onChanged: (val) {
                          context
                              .read<ChatCubit>()
                              .setTyping(val.trim().isNotEmpty);
                        },
                        decoration: InputDecoration(
                          hintText: 'Type a message...',
                          hintStyle: AppTheme.font(
                            color: textSecondary.withValues(alpha: 0.6),
                            fontSize: 14,
                          ),
                          filled: true,
                          fillColor: inputBg,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onSubmitted: (_) => _send(context),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => _send(context),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent,
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.30),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.send,
                          color: AppTheme.onAccent(context),
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // TikTok-style Moving Sticker / GIF Drawer
              if (_showStickerPicker)
                _buildStickerDrawer(
                  context,
                  height: maxDrawerHeight,
                  isDark: isDark,
                  accent: accent,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  borderColor: borderColor,
                ),
            ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTypingIndicator(
    List<String> names,
    Color textSecondary,
    Color accent,
  ) {
    final label = names.length == 1
        ? '${names.first} is typing...'
        : '${names.join(', ')} are typing...';
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
      child: Row(
        children: [
          SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(
              strokeWidth: 1.8,
              color: accent,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: AppTheme.font(
              color: textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStickerDrawer(
    BuildContext ctx, {
    required double height,
    required bool isDark,
    required Color accent,
    required Color textPrimary,
    required Color textSecondary,
    required Color borderColor,
  }) {
    final inputBg = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A1A1E) : const Color(0xFFF3EFE6),
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: Column(
        children: [
          // Tabs (GIFs / Moving Stickers) + Search input
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
            child: Row(
              children: [
                _gifTabChip(
                  ctx,
                  label: 'GIFs',
                  selected: !_gifStickersOnly,
                  accent: accent,
                  isDark: isDark,
                  textSecondary: textSecondary,
                  onTap: () {
                    if (_gifStickersOnly) {
                      setState(() => _gifStickersOnly = false);
                      _loadGifs();
                    }
                  },
                ),
                const SizedBox(width: 6),
                _gifTabChip(
                  ctx,
                  label: 'Stickers',
                  selected: _gifStickersOnly,
                  accent: accent,
                  isDark: isDark,
                  textSecondary: textSecondary,
                  onTap: () {
                    if (!_gifStickersOnly) {
                      setState(() => _gifStickersOnly = true);
                      _loadGifs();
                    }
                  },
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 32,
                    child: TextField(
                      controller: _gifSearchController,
                      style: AppTheme.font(color: textPrimary, fontSize: 12.5),
                      onChanged: (val) {
                        _gifSearchDebounce?.cancel();
                        _gifSearchDebounce = Timer(
                          const Duration(milliseconds: 400),
                          () => _loadGifs(query: val),
                        );
                      },
                      decoration: InputDecoration(
                        hintText: 'Search GIFs & stickers...',
                        hintStyle: AppTheme.font(
                          color: textSecondary.withValues(alpha: 0.6),
                          fontSize: 12,
                        ),
                        prefixIcon: Icon(
                          Icons.search,
                          size: 16,
                          color: textSecondary,
                        ),
                        filled: true,
                        fillColor: inputBg,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 0,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // GIF / Sticker Grid
          Expanded(
            child: _gifLoading
                ? Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: accent,
                    ),
                  )
                : _gifItems.isNotEmpty
                    ? GridView.builder(
                        padding: const EdgeInsets.fromLTRB(10, 2, 10, 8),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 6,
                          crossAxisSpacing: 6,
                          childAspectRatio: 1.25,
                        ),
                        itemCount: _gifItems.length,
                        itemBuilder: (_, i) {
                          final item = _gifItems[i];
                          return InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => _sendGif(ctx, item),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.05)
                                    : Colors.black.withValues(alpha: 0.05),
                                child: Image.network(
                                  item.previewUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Center(
                                    child: Icon(
                                      Icons.broken_image_outlined,
                                      size: 20,
                                      color: textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      )
                    : _gifError != null
                        ? GridView.builder(
                            padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                              childAspectRatio: 0.95,
                            ),
                            itemCount: AnimatedStickerCatalog.all.length,
                            itemBuilder: (_, i) {
                              final spec = AnimatedStickerCatalog.all[i];
                              return InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => _sendSticker(ctx, spec),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.04)
                                        : Colors.white.withValues(alpha: 0.7),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  alignment: Alignment.center,
                                  child: AnimatedStickerWidget(
                                    spec: spec,
                                    size: 46,
                                    showLabel: true,
                                  ),
                                ),
                              );
                            },
                          )
                        : Center(
                            child: Text(
                              'No GIFs found',
                              style: AppTheme.font(
                                color: textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _gifTabChip(
    BuildContext ctx, {
    required String label,
    required bool selected,
    required Color accent,
    required bool isDark,
    required Color textSecondary,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? accent
              : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.06)),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: AppTheme.font(
            color: selected ? AppTheme.onAccent(ctx) : textSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Future<void> _sendGif(BuildContext ctx, GifItem item) async {
    final reply = _replyingTo;
    setState(() {
      _replyingTo = null;
      _showStickerPicker = false;
    });
    final sent = await ctx.read<ChatCubit>().sendGif(
          gifUrl: item.url,
          title: item.title,
          replyTo: reply,
        );
    if (!sent && mounted && ctx.mounted) {
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(
          content: const Text('Failed to send GIF. Please try again.'),
          backgroundColor: AppTheme.accent(ctx),
        ),
      );
    }
  }

  Future<void> _sendSticker(BuildContext ctx, AnimatedStickerSpec spec) async {
    final reply = _replyingTo;
    setState(() {
      _replyingTo = null;
      _showStickerPicker = false;
    });
    final sent = await ctx.read<ChatCubit>().sendSticker(
          stickerId: spec.id,
          label: spec.label,
          replyTo: reply,
        );
    if (!sent && mounted && ctx.mounted) {
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(
          content: const Text('Failed to send sticker. Please try again.'),
          backgroundColor: AppTheme.accent(ctx),
        ),
      );
    }
  }

  Future<void> _send(BuildContext ctx) async {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;
    final reply = _replyingTo;
    _msgController.clear();
    setState(() => _replyingTo = null);
    _inputFocusNode.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _inputFocusNode.requestFocus();
    });
    final sent = await ctx.read<ChatCubit>().sendMessage(text, replyTo: reply);
    if (!sent && mounted && ctx.mounted) {
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(
          content: const Text('Failed to send message. Please try again.'),
          backgroundColor: AppTheme.accent(ctx),
        ),
      );
    }
  }

  void _showMessageActions(BuildContext ctx, ChatMessage msg) {
    final isDark = AppTheme.isDark(ctx);
    final textPrimary = AppTheme.textPrimary(ctx);
    final accent = AppTheme.accent(ctx);

    showModalBottomSheet<void>(
      context: ctx,
      backgroundColor: isDark ? const Color(0xFF1E1E22) : const Color(0xFFFAF7F0),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Quick Emoji Reaction Picker
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: _reactionEmojis.map((emoji) {
                    return InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        ctx.read<ChatCubit>().toggleReaction(msg.id, emoji);
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(emoji, style: const TextStyle(fontSize: 26)),
                      ),
                    );
                  }).toList(),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.reply, color: accent),
                  title: Text(
                    'Reply',
                    style: AppTheme.font(
                      color: textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    setState(() => _replyingTo = msg);
                    _inputFocusNode.requestFocus();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMessage(ChatMessage msg) {
    final isDark = AppTheme.isDark(context);
    final accent = AppTheme.accent(context);
    final textPrimary = AppTheme.textPrimary(context);
    final textSecondary = AppTheme.textSecondary(context);

    if (msg.isSystem) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : AppTheme.lightSurfaceContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              msg.text,
              style: AppTheme.font(color: textSecondary, fontSize: 12),
            ),
          ),
        ),
      );
    }

    final myUid = AuthService.currentUid;
    final isMe = msg.senderUid == myUid;
    final otherBubbleBg = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : AppTheme.lightSurfaceContainer;
    final stickerSpec =
        msg.isSticker ? AnimatedStickerCatalog.findById(msg.stickerId) : null;

    return Dismissible(
      key: ValueKey('swipe_${msg.id}'),
      direction: DismissDirection.startToEnd,
      confirmDismiss: (_) async {
        setState(() => _replyingTo = msg);
        _inputFocusNode.requestFocus();
        return false;
      },
      background: Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Icon(Icons.reply, color: accent, size: 20),
        ),
      ),
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: GestureDetector(
          onLongPress: () => _showMessageActions(context, msg),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.72,
            ),
            child: Column(
              crossAxisAlignment:
                  isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (!isMe)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 2),
                    child: Text(
                      msg.senderName,
                      style: AppTheme.font(
                        color: textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),

                // Bubble, Tenor GIF, or Animated Sticker
                if (msg.isGif)
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: isMe ? accent.withValues(alpha: 0.18) : otherBubbleBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (msg.hasReply)
                          _buildQuotedPreview(
                            msg,
                            isMe: isMe,
                            accent: accent,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                            isDark: isDark,
                          ),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            msg.gifUrl!,
                            width: 175,
                            height: 132,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => SizedBox(
                              width: 175,
                              height: 90,
                              child: Center(
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  color: textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else if (stickerSpec != null)
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: isMe
                          ? accent.withValues(alpha: 0.14)
                          : otherBubbleBg.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (msg.hasReply)
                          _buildQuotedPreview(
                            msg,
                            isMe: isMe,
                            accent: accent,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                            isDark: isDark,
                          ),
                        AnimatedStickerWidget(
                          spec: stickerSpec,
                          size: 68,
                          showLabel: true,
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isMe ? accent : otherBubbleBg,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(16),
                        topRight: const Radius.circular(16),
                        bottomLeft: Radius.circular(isMe ? 16 : 4),
                        bottomRight: Radius.circular(isMe ? 4 : 16),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (msg.hasReply)
                          _buildQuotedPreview(
                            msg,
                            isMe: isMe,
                            accent: accent,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                            isDark: isDark,
                          ),
                        Text(
                          msg.text,
                          style: AppTheme.font(
                            color: isMe
                                ? AppTheme.onAccent(context)
                                : textPrimary,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Reaction Pills
                if (msg.reactions.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: msg.reactions.entries.map((entry) {
                        final emoji = entry.key;
                        final uids = entry.value;
                        final reactedByMe = uids.contains(myUid);
                        return GestureDetector(
                          onTap: () => context
                              .read<ChatCubit>()
                              .toggleReaction(msg.id, emoji),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: reactedByMe
                                  ? accent.withValues(alpha: 0.22)
                                  : (isDark
                                        ? Colors.white.withValues(alpha: 0.10)
                                        : Colors.black.withValues(alpha: 0.06)),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: reactedByMe
                                    ? accent
                                    : Colors.transparent,
                                width: 1,
                              ),
                            ),
                            child: Text(
                              '$emoji ${uids.length}',
                              style: AppTheme.font(
                                color: textPrimary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuotedPreview(
    ChatMessage msg, {
    required bool isMe,
    required Color accent,
    required Color textPrimary,
    required Color textSecondary,
    required bool isDark,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isMe
            ? Colors.black.withValues(alpha: 0.16)
            : (isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.05)),
        borderRadius: BorderRadius.circular(8),
        border: Border(
          left: BorderSide(
            color: isMe ? AppTheme.onAccent(context) : accent,
            width: 2.5,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            msg.replyToSender ?? 'Watcher',
            style: AppTheme.font(
              color: isMe ? AppTheme.onAccent(context) : accent,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            msg.replyToText ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.font(
              color: isMe
                  ? AppTheme.onAccent(context).withValues(alpha: 0.85)
                  : textSecondary,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}
