import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_service.dart';
import '../../domain/entities/chat_message.dart';
import '../cubits/chat_cubit.dart';
import '../cubits/chat_state.dart';

/// Slide-up chat panel for the Watch Together room.
class ChatPanel extends StatefulWidget {
  final String roomId;
  final VoidCallback onClose;

  const ChatPanel({super.key, required this.roomId, required this.onClose});

  @override
  State<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends State<ChatPanel> {
  final _msgController = TextEditingController();
  final _scrollController = ScrollController();
  final _inputFocusNode = FocusNode();

  @override
  void dispose() {
    _msgController.dispose();
    _scrollController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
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
          child: Column(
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
                      _scrollToBottom();
                      return state.messages.isEmpty
                          ? Center(
                              child: Text(
                                'No messages yet',
                                style: AppTheme.font(
                                  color: textSecondary.withValues(alpha: 0.6),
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

              // Input
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: borderColor)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _msgController,
                        focusNode: _inputFocusNode,
                        textInputAction: TextInputAction.send,
                        style: AppTheme.font(color: textPrimary, fontSize: 14),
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
            ],
          ),
        ),
      ),
    );
  }

  void _send(BuildContext ctx) {
    final text = _msgController.text.trim();
    if (text.isNotEmpty) {
      ctx.read<ChatCubit>().sendMessage(text);
      _msgController.clear();
    }
    _inputFocusNode.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _inputFocusNode.requestFocus();
    });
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
                  ? Colors.white.withValues(alpha: 0.06)
                  : AppTheme.lightSurfaceContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              msg.text,
              style: AppTheme.font(
                color: textSecondary,
                fontSize: 12,
              ).copyWith(fontStyle: FontStyle.italic),
            ),
          ),
        ),
      );
    }

    final isMe = msg.senderUid == AuthService.currentUid;
    final bubbleColor = isMe
        ? accent.withValues(alpha: isDark ? 0.88 : 1.0)
        : (isDark
              ? Colors.white.withValues(alpha: 0.1)
              : AppTheme.lightSurfaceContainer);
    final msgTextColor = isMe ? AppTheme.onAccent(context) : textPrimary;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.7,
        ),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMe ? 16 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 16),
          ),
        ),
        child: Column(
          crossAxisAlignment: isMe
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            if (!isMe)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  msg.senderName,
                  style: AppTheme.font(
                    color: AppTheme.accentText(context),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            Text(
              msg.text,
              style: AppTheme.font(color: msgTextColor, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}
