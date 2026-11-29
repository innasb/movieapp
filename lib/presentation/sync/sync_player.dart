import 'dart:async';

/// A playback event reported by the embedded player.
class PlayerEvent {
  /// 'play' | 'pause' | 'seeked' | 'timeupdate' | 'ended'
  final String type;
  final int positionMs;
  final int? durationMs;

  const PlayerEvent(this.type, this.positionMs, {this.durationMs});

  @override
  String toString() => 'PlayerEvent($type @ ${positionMs}ms)';
}

/// Minimal abstraction over the embedded video player so the sync engine is
/// independent of how the player is hosted (web iframe, webview, ...).
abstract class SyncPlayer {
  /// Events coming FROM the player (user clicks inside the player controls,
  /// periodic time updates, ...).
  Stream<PlayerEvent> get events;

  /// Best-effort commands (the player may ignore them; the sync engine
  /// verifies the effect and falls back to [load]).
  void play();
  void pause();
  void seek(int positionMs);

  /// Hard (re)load of the player at [startAtMs]. Always works, but costs a
  /// reload/buffer.
  void load({required int startAtMs, required bool autoplay});

  void dispose();
}

/// No-op player used on platforms without a sync bridge.
class NoopSyncPlayer implements SyncPlayer {
  final _ctrl = StreamController<PlayerEvent>.broadcast();
  @override
  Stream<PlayerEvent> get events => _ctrl.stream;
  @override
  void play() {}
  @override
  void pause() {}
  @override
  void seek(int positionMs) {}
  @override
  void load({required int startAtMs, required bool autoplay}) {}
  @override
  void dispose() => _ctrl.close();
}
