import 'package:equatable/equatable.dart';

/// Type of chat message.
enum MessageType {
  text,    // Regular user message
  system,  // System notification (join, leave, pause, etc.)
  sticker, // Animated sticker message
  gif,     // Tenor / Giphy GIF or moving sticker URL
}

/// Represents a chat message in a Watch Together room.
class ChatMessage extends Equatable {
  final String id;
  final String senderUid;
  final String senderName;
  final String text;
  final DateTime timestamp;
  final MessageType type;
  final String? stickerId;
  final String? gifUrl;
  final String? replyToId;
  final String? replyToSender;
  final String? replyToText;
  final Map<String, List<String>> reactions;

  const ChatMessage({
    required this.id,
    required this.senderUid,
    required this.senderName,
    required this.text,
    required this.timestamp,
    this.type = MessageType.text,
    this.stickerId,
    this.gifUrl,
    this.replyToId,
    this.replyToSender,
    this.replyToText,
    this.reactions = const {},
  });

  /// Whether this message is from the system.
  bool get isSystem => type == MessageType.system;

  /// Whether this message is an animated sticker.
  bool get isSticker => type == MessageType.sticker;

  /// Whether this message is a Tenor/Giphy GIF.
  bool get isGif => type == MessageType.gif && gifUrl != null && gifUrl!.isNotEmpty;

  /// Whether this message quotes another message.
  bool get hasReply => replyToId != null && replyToId!.isNotEmpty;

  @override
  List<Object?> get props => [
    id,
    senderUid,
    senderName,
    text,
    timestamp,
    type,
    stickerId,
    gifUrl,
    replyToId,
    replyToSender,
    replyToText,
    reactions,
  ];
}
