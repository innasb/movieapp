import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/chat_message.dart';

/// Firestore serialization model for ChatMessage.
class ChatMessageModel extends ChatMessage {
  const ChatMessageModel({
    required super.id,
    required super.senderUid,
    required super.senderName,
    required super.text,
    required super.timestamp,
    super.type,
    super.stickerId,
    super.gifUrl,
    super.replyToId,
    super.replyToSender,
    super.replyToText,
    super.reactions,
  });

  factory ChatMessageModel.fromFirestore(DocumentSnapshot doc) {
    final raw = doc.data();
    final data = raw is Map<String, dynamic> ? raw : <String, dynamic>{};

    final typeStr = data['type']?.toString();
    final MessageType type;
    if (typeStr == 'system') {
      type = MessageType.system;
    } else if (typeStr == 'sticker') {
      type = MessageType.sticker;
    } else if (typeStr == 'gif') {
      type = MessageType.gif;
    } else {
      type = MessageType.text;
    }

    final parsedReactions = <String, List<String>>{};
    final rawReactions = data['reactions'];
    if (rawReactions is Map) {
      rawReactions.forEach((emoji, uids) {
        if (uids is List) {
          final list = uids.map((e) => e.toString()).toList();
          if (list.isNotEmpty) {
            parsedReactions[emoji.toString()] = list;
          }
        }
      });
    }

    return ChatMessageModel(
      id: doc.id,
      senderUid: data['senderUid']?.toString() ?? '',
      senderName: data['senderName']?.toString() ?? 'Watcher',
      text: data['text']?.toString() ?? '',
      timestamp: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      type: type,
      stickerId: data['stickerId']?.toString(),
      gifUrl: data['gifUrl']?.toString(),
      replyToId: data['replyToId']?.toString(),
      replyToSender: data['replyToSender']?.toString(),
      replyToText: data['replyToText']?.toString(),
      reactions: parsedReactions,
    );
  }

  static Map<String, dynamic> toMap(ChatMessage message) {
    final String typeStr;
    switch (message.type) {
      case MessageType.system:
        typeStr = 'system';
        break;
      case MessageType.sticker:
        typeStr = 'sticker';
        break;
      case MessageType.gif:
        typeStr = 'gif';
        break;
      case MessageType.text:
        typeStr = 'text';
        break;
    }

    return {
      'senderUid': message.senderUid,
      'senderName': message.senderName,
      'text': message.text,
      'timestamp': FieldValue.serverTimestamp(),
      'type': typeStr,
      if (message.stickerId != null) 'stickerId': message.stickerId,
      if (message.gifUrl != null) 'gifUrl': message.gifUrl,
      if (message.replyToId != null) 'replyToId': message.replyToId,
      if (message.replyToSender != null) 'replyToSender': message.replyToSender,
      if (message.replyToText != null) 'replyToText': message.replyToText,
      if (message.reactions.isNotEmpty) 'reactions': message.reactions,
    };
  }
}
