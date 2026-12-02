import 'dart:async';
import 'dart:math';
import 'package:firebase_database/firebase_database.dart';
import '../../core/utils/auth_service.dart';
import '../../core/utils/server_clock.dart';
import '../../domain/entities/watch_room.dart';
import '../models/watch_room_model.dart';

/// Ephemeral live emoji reaction event sent over Firebase RTDB.
class LiveReactionEvent {
  final String id;
  final String emoji;
  final String senderUid;
  final String senderName;
  final int timestampMs;

  const LiveReactionEvent({
    required this.id,
    required this.emoji,
    required this.senderUid,
    required this.senderName,
    required this.timestampMs,
  });
}

/// Remote data source for Watch Together rooms using Firebase Realtime Database.
class RoomRemoteDataSource {
  final FirebaseDatabase _database;

  RoomRemoteDataSource({FirebaseDatabase? database})
      : _database = database ?? FirebaseDatabase.instance;

  DatabaseReference get _roomsRef => _database.ref('rooms');
  DatabaseReference get _codesRef => _database.ref('roomCodes');

  /// Generate a 6-character room code that is easy to read and share.
  String _generateRoomCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();
    return List.generate(6, (_) => chars[random.nextInt(chars.length)]).join();
  }

  /// Create a new watch room.
  Future<WatchRoom> createRoom({
    required int contentId,
    required String contentType,
    int? season,
    int? episode,
    String? subOrDub,
  }) async {
    final user = await AuthService.ensureAuthenticated();
    final uid = user.uid;
    final displayName = AuthService.displayName;

    // Generate unique room code
    String roomCode;
    bool codeExists = true;
    do {
      roomCode = _generateRoomCode();
      final snapshot = await _codesRef.child(roomCode).get();
      codeExists = snapshot.exists;
    } while (codeExists);

    // Create room
    final roomRef = _roomsRef.push();
    final roomId = roomRef.key!;
    final now = DateTime.now();

    final roomData = WatchRoomModel(
      roomId: roomId,
      roomCode: roomCode,
      hostUid: uid,
      members: {
        uid: RoomMember(
          uid: uid,
          displayName: displayName,
          isOnline: true,
          joinedAt: now,
          lastSeen: now,
        ),
      },
      playbackState: PlaybackState.initial(uid),
      contentId: contentId,
      contentType: contentType,
      season: season,
      episode: episode,
      subOrDub: subOrDub,
      createdAt: now,
    );

    // Write room data (playback timestamp comes from the server clock)
    final roomMap = roomData.toMap();
    (roomMap['playbackState'] as Map<String, dynamic>)['updatedAt'] =
        ServerValue.timestamp;
    await roomRef.set(roomMap);

    // Write member data
    await roomRef.child('members/$uid').set({
      'displayName': displayName,
      'isOnline': true,
      'joinedAt': now.millisecondsSinceEpoch,
      'lastSeen': now.millisecondsSinceEpoch,
    });

    // Map room code to room ID for quick lookup
    await _codesRef.child(roomCode).set(roomId);

    // Set up disconnect hooks
    await _setupDisconnectHooks(roomId, uid);

    return roomData;
  }

  /// Read a snapshot reliably on both Web and Mobile without hanging on `.get()`.
  Future<DataSnapshot> _readSnapshot(DatabaseReference ref) async {
    final event = await ref.once().timeout(const Duration(seconds: 10));
    return event.snapshot;
  }

  /// Join a room by its 6-character code.
  Future<WatchRoom> joinRoom(String roomCode) async {
    final user = await AuthService.ensureAuthenticated();
    final uid = user.uid;
    final displayName = AuthService.displayName;

    // Look up room ID from code
    final codeSnapshot =
        await _readSnapshot(_codesRef.child(roomCode.toUpperCase()));
    if (!codeSnapshot.exists || codeSnapshot.value == null) {
      throw Exception('Room not found. Check the code and try again.');
    }

    final roomId = codeSnapshot.value.toString();

    // Check if room exists
    final roomSnapshot = await _readSnapshot(_roomsRef.child(roomId));
    if (!roomSnapshot.exists || roomSnapshot.value == null) {
      // Clean up stale code
      await _codesRef.child(roomCode.toUpperCase()).remove();
      throw Exception('This room no longer exists.');
    }

    final now = DateTime.now();
    final memberMap = {
      'displayName': displayName,
      'isOnline': true,
      'joinedAt': now.millisecondsSinceEpoch,
      'lastSeen': now.millisecondsSinceEpoch,
    };

    // Add member to room
    await _roomsRef.child('$roomId/members/$uid').set(memberMap);

    // Set up disconnect hooks (non-blocking timeout so Web never stalls)
    try {
      await _setupDisconnectHooks(roomId, uid)
          .timeout(const Duration(seconds: 3));
    } catch (_) {}

    final roomData = Map<dynamic, dynamic>.from(roomSnapshot.value as Map);
    final members = Map<dynamic, dynamic>.from(
        (roomData['members'] as Map?) ?? <dynamic, dynamic>{});
    members[uid] = memberMap;
    roomData['members'] = members;

    return WatchRoomModel.fromMap(roomId, roomData);
  }

  /// Leave a room. Cleans up if last member.
  Future<void> leaveRoom(String roomId) async {
    final uid = AuthService.currentUid;
    if (uid.isEmpty) return;

    // Cancel onDisconnect hooks before removing member so closing the tab/app
    // later doesn't recreate a ghost offline member entry.
    final memberRef = _roomsRef.child('$roomId/members/$uid');
    try {
      await memberRef.child('isOnline').onDisconnect().cancel();
      await memberRef.child('buffering').onDisconnect().cancel();
      await memberRef.child('lastSeen').onDisconnect().cancel();
    } catch (_) {}

    // Remove member
    await memberRef.remove();

    // Check if room is now empty
    final membersSnapshot = await _roomsRef.child('$roomId/members').get();
    if (!membersSnapshot.exists ||
        (membersSnapshot.value as Map?)?.isEmpty == true) {
      // Get room code before deleting
      final roomSnapshot = await _roomsRef.child(roomId).get();
      if (roomSnapshot.exists) {
        final roomData = Map<dynamic, dynamic>.from(roomSnapshot.value as Map);
        final roomCode = roomData['roomCode']?.toString();
        if (roomCode != null) {
          await _codesRef.child(roomCode).remove();
        }
      }
      // Delete the room
      await _roomsRef.child(roomId).remove();
    } else {
      // Pause playback when someone leaves — at the position the room is at
      // right now (computed from the authoritative state), so the others
      // don't jump back to a stale timestamp.
      final psSnap = await _roomsRef.child('$roomId/playbackState').get();
      int? positionMs;
      if (psSnap.exists && psSnap.value is Map) {
        final ps = PlaybackStateModel.fromMap(psSnap.value as Map);
        positionMs = ps.expectedPositionMs(ServerClock.instance.nowMs());
      }
      await updatePlaybackState(
        roomId: roomId,
        isPlaying: false,
        positionMs: positionMs,
        originId: 'leave-$uid',
        reason: 'user_left',
      );
    }
  }

  /// Fetch the latest room snapshot once (used by late joiners / reconnects
  /// so they can apply the current state BEFORE starting playback).
  Future<WatchRoom> fetchRoom(String roomId) async {
    final snap = await _readSnapshot(_roomsRef.child(roomId));
    if (!snap.exists || snap.value == null) {
      throw Exception('Room has been deleted.');
    }
    return WatchRoomModel.fromMap(
      roomId,
      Map<dynamic, dynamic>.from(snap.value as Map),
    );
  }

  /// Emits true/false whenever the RTDB connection goes up/down.
  Stream<bool> connectionChanges() {
    return _database
        .ref('.info/connected')
        .onValue
        .map((e) => e.snapshot.value == true);
  }

  /// Listen to room state changes in real-time.
  Stream<WatchRoom> listenToRoom(String roomId) {
    return _roomsRef.child(roomId).onValue.map((event) {
      if (event.snapshot.value == null) {
        throw Exception('Room has been deleted.');
      }
      return WatchRoomModel.fromMap(
        roomId,
        Map<dynamic, dynamic>.from(event.snapshot.value as Map),
      );
    });
  }

  /// Write the authoritative playback state (play/pause/seek).
  ///
  /// `updatedAt` is a SERVER timestamp so all clients share one clock.
  /// [originId] identifies the writing client session so it can ignore
  /// its own echo.
  Future<void> updatePlaybackState({
    required String roomId,
    required bool isPlaying,
    int? positionMs,
    required String originId,
    String reason = 'user',
  }) async {
    final uid = AuthService.currentUid;
    final updates = <String, dynamic>{
      'isPlaying': isPlaying,
      'updatedAt': ServerValue.timestamp,
      'updatedBy': uid,
      'originId': originId,
      'reason': reason,
      'seq': ServerValue.increment(1),
    };
    if (positionMs != null) {
      updates['positionMs'] = positionMs < 0 ? 0 : positionMs;
    }

    await _roomsRef.child('$roomId/playbackState').update(updates);

    // Update member's lastSeen
    await _roomsRef.child('$roomId/members/$uid/lastSeen').set(
      ServerValue.timestamp,
    );
  }

  /// Publish whether this member's player is buffering.
  Future<void> setBuffering(String roomId, bool buffering) async {
    final uid = AuthService.currentUid;
    if (uid.isEmpty) return;
    await _roomsRef.child('$roomId/members/$uid/buffering').set(buffering);
  }

  /// Set up Firebase onDisconnect hooks.
  /// When a user disconnects unexpectedly, this will set their isOnline to
  /// false and clear their buffering flag.
  ///
  /// NOTE: we intentionally no longer pause the room from onDisconnect: the
  /// server cannot compute the correct `positionMs` at that moment, so the
  /// pause would rewind everybody to a stale timestamp. Other members see the
  /// disconnect overlay instead.
  Future<void> _setupDisconnectHooks(String roomId, String uid) async {
    final memberRef = _roomsRef.child('$roomId/members/$uid');

    await memberRef.child('isOnline').onDisconnect().set(false);
    await memberRef.child('buffering').onDisconnect().set(false);
    await memberRef.child('lastSeen').onDisconnect().set(
      ServerValue.timestamp,
    );
  }

  /// Mark a member as online (used for reconnection).
  Future<void> setMemberOnline(String roomId) async {
    final uid = AuthService.currentUid;
    if (uid.isEmpty) return;

    await _roomsRef.child('$roomId/members/$uid').update({
      'isOnline': true,
      'lastSeen': DateTime.now().millisecondsSinceEpoch,
    });

    // Re-setup disconnect hooks
    await _setupDisconnectHooks(roomId, uid);
  }

  /// Check if a room exists by code.
  Future<bool> roomExistsByCode(String roomCode) async {
    final snapshot = await _codesRef.child(roomCode.toUpperCase()).get();
    return snapshot.exists;
  }

  /// Send an ephemeral live emoji reaction to everyone in the room.
  Future<void> sendLiveReaction(String roomId, String emoji) async {
    final uid = AuthService.currentUid;
    if (uid.isEmpty) return;
    final ref = _roomsRef.child('$roomId/liveReactions').push();
    await ref.set({
      'emoji': emoji,
      'senderUid': uid,
      'senderName': AuthService.displayName,
      'timestamp': ServerValue.timestamp,
    });
  }

  /// Listen to newly added live emoji reactions in [roomId].
  Stream<LiveReactionEvent> listenToLiveReactions(String roomId) {
    final listenStartedMs = ServerClock.instance.nowMs();
    return _roomsRef
        .child('$roomId/liveReactions')
        .limitToLast(5)
        .onChildAdded
        .where((event) => event.snapshot.value is Map)
        .map((event) {
          final data = Map<dynamic, dynamic>.from(event.snapshot.value as Map);
          return LiveReactionEvent(
            id: event.snapshot.key ?? '',
            emoji: data['emoji']?.toString() ?? '❤️',
            senderUid: data['senderUid']?.toString() ?? '',
            senderName: data['senderName']?.toString() ?? 'Watcher',
            timestampMs: (data['timestamp'] as num?)?.toInt() ?? 0,
          );
        })
        .where(
          (reaction) =>
              reaction.timestampMs == 0 ||
              reaction.timestampMs >= listenStartedMs - 5000,
        );
  }

  /// Publish or clear this user's typing status in [roomId].
  Future<void> setTyping(String roomId, bool isTyping) async {
    final uid = AuthService.currentUid;
    if (uid.isEmpty) return;
    final ref = _roomsRef.child('$roomId/typing/$uid');
    if (isTyping) {
      try {
        await ref.onDisconnect().remove();
      } catch (_) {}
      await ref.set({
        'name': AuthService.displayName,
        'updatedAt': ServerValue.timestamp,
      });
    } else {
      await ref.remove();
    }
  }

  /// Listen to names of other users currently typing in [roomId].
  Stream<List<String>> listenToTyping(String roomId) {
    return _roomsRef.child('$roomId/typing').onValue.map((event) {
      final val = event.snapshot.value;
      if (val is! Map) return const <String>[];
      final myUid = AuthService.currentUid;
      final nowMs = ServerClock.instance.nowMs();
      final names = <String>[];
      val.forEach((uid, data) {
        if (uid.toString() == myUid || data is! Map) return;
        final updatedAt = (data['updatedAt'] as num?)?.toInt() ?? 0;
        // Ignore stale typing entries older than 8s
        if (nowMs - updatedAt <= 8000 || updatedAt == 0) {
          final name = data['name']?.toString();
          if (name != null && name.isNotEmpty) {
            names.add(name);
          }
        }
      });
      return names;
    });
  }
}
