import 'package:equatable/equatable.dart';

/// Represents a Watch Together room.
class WatchRoom extends Equatable {
  final String roomId;
  final String roomCode;
  final String hostUid;
  final Map<String, RoomMember> members;
  final PlaybackState playbackState;
  final int contentId;
  final String contentType; // 'movie' | 'tv' | 'anime'
  final int? season;
  final int? episode;
  final String? subOrDub;
  final DateTime createdAt;

  const WatchRoom({
    required this.roomId,
    required this.roomCode,
    required this.hostUid,
    required this.members,
    required this.playbackState,
    required this.contentId,
    required this.contentType,
    this.season,
    this.episode,
    this.subOrDub,
    required this.createdAt,
  });

  /// Number of online members.
  int get onlineCount => members.values.where((m) => m.isOnline).length;

  /// Check if all members are online.
  bool get allMembersOnline => members.values.every((m) => m.isOnline);

  /// Check if at least one member is disconnected.
  bool get hasMemberDisconnected => members.values.any((m) => !m.isOnline);

  /// Online members (other than [exceptUid]) whose player is currently buffering.
  List<RoomMember> bufferingMembers({String? exceptUid}) => members.values
      .where((m) => m.isOnline && m.buffering && m.uid != exceptUid)
      .toList();

  @override
  List<Object?> get props => [
        roomId, roomCode, hostUid, members, playbackState,
        contentId, contentType, season, episode, subOrDub, createdAt,
      ];
}

/// Represents a member in the watch room.
class RoomMember extends Equatable {
  final String uid;
  final String displayName;
  final bool isOnline;
  final DateTime joinedAt;
  final DateTime lastSeen;

  /// True while this member's player is stalled/buffering.
  final bool buffering;

  const RoomMember({
    required this.uid,
    required this.displayName,
    required this.isOnline,
    required this.joinedAt,
    required this.lastSeen,
    this.buffering = false,
  });

  @override
  List<Object?> get props =>
      [uid, displayName, isOnline, joinedAt, lastSeen, buffering];
}

/// The synchronized playback state for the room.
///
/// This is the SINGLE SOURCE OF TRUTH for playback. It is a snapshot:
/// "at server time [updatedAtMs] the video was at [positionMs] and was
/// [isPlaying]". Every client derives the live position from it with
/// [expectedPositionMs].
class PlaybackState extends Equatable {
  final bool isPlaying;

  /// Video position (ms) at the moment of [updatedAtMs].
  final int positionMs;

  /// Server timestamp (ms since epoch, written with ServerValue.timestamp).
  final int updatedAtMs;

  /// uid of the user who changed the state.
  final String updatedBy;

  /// Per-tab/session id of the client that wrote this state. Used to
  /// recognise our own writes and avoid feedback loops (two tabs of the same
  /// browser share a uid, so uid alone is not enough).
  final String originId;

  /// Monotonic counter incremented on every write (ServerValue.increment).
  final int seq;

  /// 'play' | 'pause' | 'seek' | 'user_left' | 'initial' ...
  final String reason;

  const PlaybackState({
    required this.isPlaying,
    required this.positionMs,
    required this.updatedAtMs,
    required this.updatedBy,
    this.originId = '',
    this.seq = 0,
    this.reason = 'initial',
  });

  /// Default initial playback state.
  factory PlaybackState.initial(String uid) {
    return PlaybackState(
      isPlaying: false,
      positionMs: 0,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      updatedBy: uid,
      reason: 'initial',
    );
  }

  /// Where the video should be right now, given the current server time.
  /// positionMs + (now - updatedAt) when playing, positionMs when paused.
  int expectedPositionMs(int serverNowMs) {
    if (!isPlaying) return positionMs;
    final elapsed = serverNowMs - updatedAtMs;
    return positionMs + (elapsed > 0 ? elapsed : 0);
  }

  /// Backwards-compatible accessor (seconds).
  double get currentTime => positionMs / 1000.0;

  DateTime get updatedAt => DateTime.fromMillisecondsSinceEpoch(updatedAtMs);

  /// Identity of a specific state write (used to skip re-applying the same
  /// state when the room snapshot changes for unrelated reasons, e.g. a
  /// member's lastSeen).
  String get versionKey => '$seq|$updatedAtMs|$originId|$isPlaying|$positionMs';

  @override
  List<Object?> get props =>
      [isPlaying, positionMs, updatedAtMs, updatedBy, originId, seq, reason];
}
