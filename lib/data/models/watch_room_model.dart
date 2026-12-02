import '../../domain/entities/watch_room.dart';

/// Firebase serialization model for WatchRoom.
class WatchRoomModel extends WatchRoom {
  const WatchRoomModel({
    required super.roomId,
    required super.roomCode,
    required super.hostUid,
    required super.members,
    required super.playbackState,
    required super.contentId,
    required super.contentType,
    super.season,
    super.episode,
    super.subOrDub,
    required super.createdAt,
  });

  factory WatchRoomModel.fromMap(String roomId, Map<dynamic, dynamic> map) {
    // Parse members
    final membersMap = <String, RoomMember>{};
    final rawMembers = map['members'];
    if (rawMembers is Map) {
      rawMembers.forEach((uid, data) {
        if (data is Map) {
          membersMap[uid.toString()] = RoomMemberModel.fromMap(
            uid.toString(),
            Map<dynamic, dynamic>.from(data),
          );
        }
      });
    }

    // Parse playback state
    final rawPlayback = map['playbackState'];
    final playback = rawPlayback is Map
        ? PlaybackStateModel.fromMap(Map<dynamic, dynamic>.from(rawPlayback))
        : PlaybackState.initial('');

    return WatchRoomModel(
      roomId: roomId,
      roomCode: map['roomCode']?.toString() ?? '',
      hostUid: map['hostUid']?.toString() ?? '',
      members: membersMap,
      playbackState: playback,
      contentId: (map['contentId'] as num?)?.toInt() ?? 0,
      contentType: map['contentType']?.toString() ?? 'movie',
      season: (map['season'] as num?)?.toInt(),
      episode: (map['episode'] as num?)?.toInt(),
      subOrDub: map['subOrDub']?.toString(),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['createdAt'] as num?)?.toInt() ?? 0,
      ),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'roomCode': roomCode,
      'hostUid': hostUid,
      'contentId': contentId,
      'contentType': contentType,
      if (season != null) 'season': season,
      if (episode != null) 'episode': episode,
      if (subOrDub != null) 'subOrDub': subOrDub,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'playbackState': PlaybackStateModel.toMapStatic(playbackState),
    };
  }
}

/// Firebase serialization for RoomMember.
class RoomMemberModel extends RoomMember {
  const RoomMemberModel({
    required super.uid,
    required super.displayName,
    required super.isOnline,
    required super.joinedAt,
    required super.lastSeen,
    super.buffering,
  });

  factory RoomMemberModel.fromMap(String uid, Map<dynamic, dynamic> map) {
    return RoomMemberModel(
      uid: uid,
      displayName: map['displayName']?.toString() ?? 'Watcher',
      isOnline: map['isOnline'] as bool? ?? false,
      joinedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['joinedAt'] as num?)?.toInt() ?? 0,
      ),
      lastSeen: DateTime.fromMillisecondsSinceEpoch(
        (map['lastSeen'] as num?)?.toInt() ?? 0,
      ),
      buffering: map['buffering'] as bool? ?? false,
    );
  }

  static Map<String, dynamic> toMap(RoomMember member) {
    return {
      'displayName': member.displayName,
      'isOnline': member.isOnline,
      'joinedAt': member.joinedAt.millisecondsSinceEpoch,
      'lastSeen': member.lastSeen.millisecondsSinceEpoch,
      'buffering': member.buffering,
    };
  }
}

/// Firebase serialization for PlaybackState.
///
/// Schema: rooms/{roomId}/playbackState = {
///   isPlaying: bool,
///   positionMs: int,          // position at updatedAt
///   updatedAt: int,           // SERVER timestamp (ServerValue.timestamp)
///   updatedBy: uid,
///   originId: clientSessionId,
///   seq: int,                 // ServerValue.increment(1)
///   reason: string
/// }
class PlaybackStateModel extends PlaybackState {
  const PlaybackStateModel({
    required super.isPlaying,
    required super.positionMs,
    required super.updatedAtMs,
    required super.updatedBy,
    super.originId,
    super.seq,
    super.reason,
  });

  factory PlaybackStateModel.fromMap(Map<dynamic, dynamic> map) {
    // Legacy rooms stored `currentTime` in seconds.
    final positionMs = (map['positionMs'] as num?)?.toInt() ??
        (((map['currentTime'] as num?)?.toDouble() ?? 0) * 1000).round();
    return PlaybackStateModel(
      isPlaying: map['isPlaying'] as bool? ?? false,
      positionMs: positionMs,
      updatedAtMs: (map['updatedAt'] as num?)?.toInt() ?? 0,
      updatedBy: map['updatedBy']?.toString() ?? '',
      originId: map['originId']?.toString() ?? '',
      seq: (map['seq'] as num?)?.toInt() ?? 0,
      reason: map['reason']?.toString() ?? 'initial',
    );
  }

  static Map<String, dynamic> toMapStatic(PlaybackState state) {
    return {
      'isPlaying': state.isPlaying,
      'positionMs': state.positionMs,
      'updatedAt': state.updatedAtMs,
      'updatedBy': state.updatedBy,
      'originId': state.originId,
      'seq': state.seq,
      'reason': state.reason,
    };
  }
}
