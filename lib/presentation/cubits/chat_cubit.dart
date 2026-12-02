import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/utils/error_mapper.dart';
import '../../data/datasources/chat_remote_data_source.dart';
import '../../data/datasources/room_remote_data_source.dart';
import '../../domain/entities/chat_message.dart';
import 'chat_state.dart';

/// Cubit managing real-time chat, reactions, stickers, and typing indicators
/// in a Watch Together room.
class ChatCubit extends Cubit<ChatState> {
  final ChatRemoteDataSource _chatDataSource;
  final RoomRemoteDataSource _roomDataSource;
  StreamSubscription? _chatSubscription;
  StreamSubscription? _typingSubscription;
  Timer? _typingIdleTimer;
  String? _roomId;
  bool _isTyping = false;
  List<String> _typingUsers = const [];

  ChatCubit({
    required ChatRemoteDataSource chatDataSource,
    RoomRemoteDataSource? roomDataSource,
  })  : _chatDataSource = chatDataSource,
        _roomDataSource = roomDataSource ?? RoomRemoteDataSource(),
        super(ChatInitial());

  /// Start listening to chat messages and typing status for a room.
  void listenToChat(String roomId) {
    _roomId = roomId;
    emit(ChatLoading());

    _chatSubscription?.cancel();
    _chatSubscription = _chatDataSource.listenToMessages(roomId).listen(
      (messages) {
        if (!isClosed) {
          emit(ChatLoaded(messages, typingUsers: _typingUsers));
        }
      },
      onError: (error) {
        if (!isClosed) {
          emit(ChatError(ErrorMapper.toUserMessage(error)));
        }
      },
    );

    _typingSubscription?.cancel();
    _typingSubscription = _roomDataSource.listenToTyping(roomId).listen(
      (names) {
        _typingUsers = names;
        final current = state;
        if (!isClosed && current is ChatLoaded) {
          emit(current.copyWith(typingUsers: names));
        }
      },
      onError: (_) {},
    );
  }

  /// Send a text message (optionally quoting [replyTo]).
  /// Returns `true` if sent, `false` on failure.
  Future<bool> sendMessage(String text, {ChatMessage? replyTo}) async {
    if (_roomId == null || text.trim().isEmpty) return false;
    setTyping(false);

    try {
      await _chatDataSource.sendMessage(
        roomId: _roomId!,
        text: text.trim(),
        replyTo: replyTo,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Send an animated sticker message.
  Future<bool> sendSticker({
    required String stickerId,
    required String label,
    ChatMessage? replyTo,
  }) async {
    if (_roomId == null) return false;
    setTyping(false);

    try {
      await _chatDataSource.sendSticker(
        roomId: _roomId!,
        stickerId: stickerId,
        label: label,
        replyTo: replyTo,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Send a Tenor/Giphy GIF or moving sticker.
  Future<bool> sendGif({
    required String gifUrl,
    required String title,
    ChatMessage? replyTo,
  }) async {
    if (_roomId == null) return false;
    setTyping(false);

    try {
      await _chatDataSource.sendGif(
        roomId: _roomId!,
        gifUrl: gifUrl,
        title: title,
        replyTo: replyTo,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Toggle an emoji reaction on a specific chat message.
  Future<void> toggleReaction(String messageId, String emoji) async {
    if (_roomId == null) return;
    try {
      await _chatDataSource.toggleReaction(
        roomId: _roomId!,
        messageId: messageId,
        emoji: emoji,
      );
    } catch (_) {}
  }

  /// Update local user's typing indicator (auto-clears after 4s idle).
  void setTyping(bool typing) {
    if (_roomId == null) return;
    _typingIdleTimer?.cancel();

    if (typing) {
      _typingIdleTimer = Timer(const Duration(seconds: 4), () {
        setTyping(false);
      });
      if (!_isTyping) {
        _isTyping = true;
        _roomDataSource.setTyping(_roomId!, true).catchError((_) {});
      }
    } else if (_isTyping) {
      _isTyping = false;
      _roomDataSource.setTyping(_roomId!, false).catchError((_) {});
    }
  }

  @override
  Future<void> close() {
    _typingIdleTimer?.cancel();
    if (_roomId != null && _isTyping) {
      _roomDataSource.setTyping(_roomId!, false).catchError((_) {});
    }
    _chatSubscription?.cancel();
    _typingSubscription?.cancel();
    return super.close();
  }
}
