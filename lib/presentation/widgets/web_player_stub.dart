import 'package:flutter/material.dart';
import '../sync/sync_player.dart';

/// Stub for non-web platforms.
Widget buildWebPlayer(String url) {
  return const Center(child: Text('Web player only available on web'));
}

/// No-op on non-web platforms.
void sendPlayerCommand(String command) {}

SyncPlayer createWebSyncPlayer(String baseUrl, {String? roomKey}) =>
    NoopSyncPlayer();

Widget buildSyncWebPlayerWidget(SyncPlayer player) =>
    const Center(child: Text('Web player only available on web'));

Stream<bool> watchWebFullscreenChanges(SyncPlayer player) =>
    const Stream<bool>.empty();

void exitWebFullscreen() {}
