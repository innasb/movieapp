import 'dart:async';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

/// Estimates Firebase server time on this client.
///
/// Firebase RTDB exposes `.info/serverTimeOffset` (server - local, in ms).
/// All playback timestamps are written with `ServerValue.timestamp`, so every
/// client must compare them against *server* time, not its own wall clock
/// (device clocks are often off by seconds).
class ServerClock {
  ServerClock._();
  static final ServerClock instance = ServerClock._();

  int _offsetMs = 0;
  bool _ready = false;
  StreamSubscription? _sub;
  final Completer<void> _readyCompleter = Completer<void>();

  int get offsetMs => _offsetMs;

  /// Current server time in ms since epoch.
  int nowMs() => DateTime.now().millisecondsSinceEpoch + _offsetMs;

  /// Starts listening to the offset (idempotent) and waits for the first
  /// value, at most [timeout].
  Future<void> ensureStarted({
    FirebaseDatabase? database,
    Duration timeout = const Duration(seconds: 3),
  }) async {
    _sub ??= (database ?? FirebaseDatabase.instance)
        .ref('.info/serverTimeOffset')
        .onValue
        .listen(
      (event) {
        final v = event.snapshot.value;
        if (v is num) {
          _offsetMs = v.toInt();
          debugPrint('[SYNC] server clock offset = ${_offsetMs}ms');
        }
        if (!_ready) {
          _ready = true;
          if (!_readyCompleter.isCompleted) _readyCompleter.complete();
        }
      },
      onError: (e) {
        debugPrint('[SYNC] server clock stream error: $e');
        if (!_ready) {
          _ready = true;
          if (!_readyCompleter.isCompleted) _readyCompleter.complete();
        }
      },
    );
    if (_ready) return;
    try {
      await _readyCompleter.future.timeout(timeout);
    } catch (_) {
      debugPrint('[SYNC] server clock offset not received in time, using 0');
    }
  }
}
