import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../data/datasources/room_remote_data_source.dart';
import '../../data/datasources/chat_remote_data_source.dart';
import '../../core/utils/auth_service.dart';
import '../../core/utils/error_mapper.dart';
import '../../core/utils/server_clock.dart';
import '../../domain/entities/watch_room.dart';
import 'watch_room_state.dart';

/// Cubit managing Watch Together room state.
class WatchRoomCubit extends Cubit<WatchRoomState> {
  final RoomRemoteDataSource _roomDataSource;
  final ChatRemoteDataSource _chatDataSource;

  StreamSubscription? _roomSubscription;
  StreamSubscription? _connectionSubscription;
  StreamSubscription<LiveReactionEvent>? _reactionSubscription;
  String? _currentRoomId;
  bool _ignorePartnerDisconnect = false;

  /// Unique id of THIS client session (tab). Written as `originId` with every
  /// playback update so we can recognise and ignore our own echoes.
  final String clientId = const Uuid().v4();

  final _reconnectController = StreamController<WatchRoom>.broadcast();
  final _reactionController = StreamController<LiveReactionEvent>.broadcast();

  /// Emits the freshly fetched room after a network reconnect.
  Stream<WatchRoom> get onReconnected => _reconnectController.stream;

  /// Emits live floating emoji reactions from any member in the room.
  Stream<LiveReactionEvent> get onLiveReaction => _reactionController.stream;

  WatchRoomCubit({
    required RoomRemoteDataSource roomDataSource,
    required ChatRemoteDataSource chatDataSource,
  }) : _roomDataSource = roomDataSource,
       _chatDataSource = chatDataSource,
       super(WatchRoomInitial());

  String? get currentRoomId => _currentRoomId;

  /// Create a new watch room.
  Future<void> createRoom({
    required int contentId,
    required String contentType,
    int? season,
    int? episode,
    String? subOrDub,
  }) async {
    emit(const WatchRoomLoading(message: 'Creating room...'));

    try {
      final room = await _roomDataSource.createRoom(
        contentId: contentId,
        contentType: contentType,
        season: season,
        episode: episode,
        subOrDub: subOrDub,
      );

      _currentRoomId = room.roomId;
      emit(WatchRoomCreated(room));

      // Send system message
      await _chatDataSource.sendSystemMessage(
        roomId: room.roomId,
        text: '${AuthService.displayName} created the room',
      );

      // Start listening to room updates
      _listenToRoom(room.roomId);
    } catch (e) {
      emit(WatchRoomError(ErrorMapper.toUserMessage(e)));
    }
  }

  /// Join an existing room by code.
  Future<void> joinRoom(String roomCode) async {
    emit(const WatchRoomLoading(message: 'Joining room...'));

    try {
      final room = await _roomDataSource.joinRoom(roomCode);
      _currentRoomId = room.roomId;

      // Send system message without blocking room navigation if slow
      unawaited(
        _chatDataSource
            .sendSystemMessage(
              roomId: room.roomId,
              text: '${AuthService.displayName} joined the room',
            )
            .catchError((_) {}),
      );

      // Emit active immediately so WatchTogetherPage navigates to /room/:id
      if (!isClosed) {
        emit(WatchRoomActive(room: room));
      }
    } catch (e) {
      if (!isClosed) {
        emit(WatchRoomError(ErrorMapper.toUserMessage(e)));
      }
    }
  }

  /// Listen to room state changes.
  void _listenToRoom(String roomId) {
    _roomSubscription?.cancel();
    _roomSubscription = _roomDataSource
        .listenToRoom(roomId)
        .listen(
          (room) {
            if (isClosed) return;
            final uid = AuthService.currentUid;

            // Check if any member is disconnected, and whether any other member
            // is still online. Only show "Continue watching alone" when NO other
            // member remains online.
            final disconnectedMembers = room.members.values
                .where((m) => !m.isOnline && m.uid != uid)
                .toList();
            final otherOnlineMembers = room.members.values
                .where((m) => m.isOnline && m.uid != uid)
                .toList();

            if (disconnectedMembers.isEmpty || otherOnlineMembers.isNotEmpty) {
              _ignorePartnerDisconnect = false;
            }

            final partnerDisconnected =
                disconnectedMembers.isNotEmpty &&
                otherOnlineMembers.isEmpty &&
                !_ignorePartnerDisconnect;
            String? disconnectMsg;
            if (partnerDisconnected) {
              final names = disconnectedMembers
                  .map((m) => m.displayName)
                  .join(', ');
              disconnectMsg = '$names lost connection...';
            }

            emit(
              WatchRoomActive(
                room: room,
                partnerDisconnected: partnerDisconnected,
                disconnectMessage: disconnectMsg,
              ),
            );
          },
          onError: (error) {
            if (isClosed) return;
            if (error.toString().contains('deleted')) {
              emit(const WatchRoomClosed(reason: 'Room has been closed.'));
            } else {
              emit(WatchRoomError(ErrorMapper.toUserMessage(error)));
            }
          },
        );
  }

  /// Write the authoritative playback state (play/pause/seek).
  Future<void> updatePlayback({
    required bool isPlaying,
    int? positionMs,
    String reason = 'user',
  }) async {
    if (_currentRoomId == null) return;

    debugPrint(
      '[SYNC] -> broadcast $reason playing=$isPlaying '
      'pos=${positionMs}ms origin=$clientId',
    );
    try {
      await _roomDataSource.updatePlaybackState(
        roomId: _currentRoomId!,
        isPlaying: isPlaying,
        positionMs: positionMs,
        originId: clientId,
        reason: reason,
      );
    } catch (e) {
      debugPrint('[SYNC] broadcast failed: $e');
    }
  }

  /// Publish our buffering flag so others can show "Waiting for X...".
  Future<void> setBuffering(bool buffering) async {
    if (_currentRoomId == null) return;
    debugPrint('[SYNC] -> buffering=$buffering');
    try {
      await _roomDataSource.setBuffering(_currentRoomId!, buffering);
    } catch (_) {}
  }

  /// Listen to an existing room by its room ID (used when navigating to /room/:id).
  ///
  /// Late joiners / page reloads: we wait for the server clock offset and
  /// FETCH the latest room state first, so the page can open the player at
  /// the correct position (startAt) and play/pause state before anything
  /// starts playing.
  Future<void> listenToExistingRoom(String roomId) async {
    _currentRoomId = roomId;
    emit(const WatchRoomLoading(message: 'Connecting to room...'));
    try {
      await AuthService.ensureAuthenticated();
      await ServerClock.instance.ensureStarted();
      await _roomDataSource.setMemberOnline(roomId);
      await _roomDataSource.setBuffering(roomId, false);
      final room = await _roomDataSource.fetchRoom(roomId);
      final ps = room.playbackState;
      debugPrint(
        '[SYNC] join: fetched latest state playing=${ps.isPlaying} '
        'pos=${ps.positionMs}ms updatedAt=${ps.updatedAtMs} '
        'expectedNow=${ps.expectedPositionMs(ServerClock.instance.nowMs())}ms',
      );
      if (isClosed) return;
      emit(WatchRoomActive(room: room));
    } catch (e) {
      if (isClosed) return;
      if (e.toString().contains('deleted')) {
        emit(const WatchRoomClosed(reason: 'Room has been closed.'));
        return;
      }
      debugPrint('[SYNC] join fetch failed: $e');
    }
    _listenToRoom(roomId);
    _watchConnection(roomId);
    _listenToLiveReactions(roomId);
  }

  void _listenToLiveReactions(String roomId) {
    _reactionSubscription?.cancel();
    _reactionSubscription = _roomDataSource
        .listenToLiveReactions(roomId)
        .listen((reaction) {
          if (!isClosed && !_reactionController.isClosed) {
            _reactionController.add(reaction);
          }
        }, onError: (_) {});
  }

  /// Send a live floating emoji reaction to everyone in the room.
  Future<void> sendLiveReaction(String emoji) async {
    if (_currentRoomId == null) return;
    try {
      await _roomDataSource.sendLiveReaction(_currentRoomId!, emoji);
    } catch (_) {}
  }

  /// Re-mark ourselves online after a network drop, and notify listeners so
  /// the sync engine re-applies the latest room state.
  void _watchConnection(String roomId) {
    _connectionSubscription?.cancel();
    bool wasConnected = true;
    _connectionSubscription = _roomDataSource.connectionChanges().listen((
      connected,
    ) async {
      debugPrint('[SYNC] RTDB connected=$connected');
      if (connected && !wasConnected) {
        debugPrint('[SYNC] reconnected -> re-registering presence & resyncing');
        try {
          await _roomDataSource.setMemberOnline(roomId);
          final room = await _roomDataSource.fetchRoom(roomId);
          _reconnectController.add(room);
        } catch (e) {
          debugPrint('[SYNC] reconnect resync failed: $e');
        }
      }
      wasConnected = connected;
    }, onError: (e) => debugPrint('[SYNC] connectionChanges error: $e'));
  }

  /// Leave or close the current room.
  Future<void> leaveRoom({bool closeRoom = false}) async {
    if (_currentRoomId == null) return;

    try {
      if (!closeRoom) {
        // Send system message before leaving
        await _chatDataSource.sendSystemMessage(
          roomId: _currentRoomId!,
          text: '${AuthService.displayName} left the room',
        );
      }

      await _roomDataSource.leaveRoom(_currentRoomId!, closeRoom: closeRoom);
    } catch (_) {}

    _roomSubscription?.cancel();
    _connectionSubscription?.cancel();
    _reactionSubscription?.cancel();
    _currentRoomId = null;
    if (!isClosed) {
      emit(
        WatchRoomClosed(
          reason: closeRoom ? 'Room has been closed.' : 'You left the room.',
        ),
      );
    }
  }

  /// Dismiss the partner-disconnected overlay and continue watching alone.
  void continueWatchingAlone() {
    _ignorePartnerDisconnect = true;
    final current = state;
    if (current is WatchRoomActive) {
      emit(current.copyWith(partnerDisconnected: false));
    }
  }

  /// Reconnect to the room (mark as online again).
  Future<void> reconnect() async {
    if (_currentRoomId == null) return;

    try {
      await _roomDataSource.setMemberOnline(_currentRoomId!);
    } catch (_) {}
  }

  @override
  Future<void> close() {
    _roomSubscription?.cancel();
    _connectionSubscription?.cancel();
    _reactionSubscription?.cancel();
    _reconnectController.close();
    _reactionController.close();
    return super.close();
  }
}
