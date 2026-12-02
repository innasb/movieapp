import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/utils/auth_service.dart';
import '../../domain/entities/chat_message.dart';
import '../models/chat_message_model.dart';

/// Remote data source for chat messages using Cloud Firestore.
class ChatRemoteDataSource {
  final FirebaseFirestore _firestore;

  ChatRemoteDataSource({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference _messagesRef(String roomId) {
    return _firestore.collection('rooms').doc(roomId).collection('messages');
  }

  /// Send a text message (optionally quoting [replyTo]).
  Future<void> sendMessage({
    required String roomId,
    required String text,
    ChatMessage? replyTo,
  }) async {
    final uid = AuthService.currentUid;
    final name = AuthService.displayName;

    final replyPreview = replyTo == null
        ? null
        : (replyTo.isGif
            ? 'GIF'
            : replyTo.isSticker
                ? 'Sticker: ${replyTo.text}'
                : replyTo.text);

    await _messagesRef(roomId).add(ChatMessageModel.toMap(
      ChatMessage(
        id: '', // Firestore will generate
        senderUid: uid,
        senderName: name,
        text: text,
        timestamp: DateTime.now(),
        type: MessageType.text,
        replyToId: replyTo?.id,
        replyToSender: replyTo?.senderName,
        replyToText: replyPreview,
      ),
    ));
  }

  /// Send an animated sticker message.
  Future<void> sendSticker({
    required String roomId,
    required String stickerId,
    required String label,
    ChatMessage? replyTo,
  }) async {
    final uid = AuthService.currentUid;
    final name = AuthService.displayName;

    final replyPreview = replyTo == null
        ? null
        : (replyTo.isGif
            ? 'GIF'
            : replyTo.isSticker
                ? 'Sticker: ${replyTo.text}'
                : replyTo.text);

    await _messagesRef(roomId).add(ChatMessageModel.toMap(
      ChatMessage(
        id: '',
        senderUid: uid,
        senderName: name,
        text: label,
        timestamp: DateTime.now(),
        type: MessageType.sticker,
        stickerId: stickerId,
        replyToId: replyTo?.id,
        replyToSender: replyTo?.senderName,
        replyToText: replyPreview,
      ),
    ));
  }

  /// Send a Tenor/Giphy GIF or moving sticker URL.
  Future<void> sendGif({
    required String roomId,
    required String gifUrl,
    required String title,
    ChatMessage? replyTo,
  }) async {
    final uid = AuthService.currentUid;
    final name = AuthService.displayName;

    final replyPreview = replyTo == null
        ? null
        : (replyTo.isGif
            ? 'GIF'
            : replyTo.isSticker
                ? 'Sticker: ${replyTo.text}'
                : replyTo.text);

    await _messagesRef(roomId).add(ChatMessageModel.toMap(
      ChatMessage(
        id: '',
        senderUid: uid,
        senderName: name,
        text: title,
        timestamp: DateTime.now(),
        type: MessageType.gif,
        gifUrl: gifUrl,
        replyToId: replyTo?.id,
        replyToSender: replyTo?.senderName,
        replyToText: replyPreview,
      ),
    ));
  }

  /// Toggle an emoji reaction from the current user on a message.
  Future<void> toggleReaction({
    required String roomId,
    required String messageId,
    required String emoji,
  }) async {
    final uid = AuthService.currentUid;
    if (uid.isEmpty || messageId.isEmpty) return;
    final docRef = _messagesRef(roomId).doc(messageId);

    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(docRef);
      if (!snap.exists) return;
      final data = snap.data() as Map<String, dynamic>? ?? {};
      final rawReactions =
          Map<String, dynamic>.from((data['reactions'] as Map?) ?? {});
      final currentUids = List<String>.from(
        (rawReactions[emoji] as List?)?.map((e) => e.toString()) ?? const [],
      );
      if (currentUids.contains(uid)) {
        currentUids.remove(uid);
      } else {
        currentUids.add(uid);
      }
      if (currentUids.isEmpty) {
        rawReactions.remove(emoji);
      } else {
        rawReactions[emoji] = currentUids;
      }
      tx.update(docRef, {'reactions': rawReactions});
    });
  }

  /// Send a system message (e.g., "User joined", "Playback paused").
  Future<void> sendSystemMessage({
    required String roomId,
    required String text,
  }) async {
    await _messagesRef(roomId).add(ChatMessageModel.toMap(
      ChatMessage(
        id: '',
        senderUid: 'system',
        senderName: 'System',
        text: text,
        timestamp: DateTime.now(),
        type: MessageType.system,
      ),
    ));
  }

  /// Listen to chat messages in real-time (ordered by timestamp).
  Stream<List<ChatMessage>> listenToMessages(String roomId) {
    return _messagesRef(roomId)
        .orderBy('timestamp', descending: false)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => ChatMessageModel.fromFirestore(doc))
          .toList();
    });
  }

  /// Delete all messages in a room (cleanup).
  Future<void> deleteRoomMessages(String roomId) async {
    final batch = _firestore.batch();
    final snapshot = await _messagesRef(roomId).get();
    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }
}
