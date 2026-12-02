import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:video_player/video_player.dart';
import 'sound_presets.dart';
import 'wav_synthesizer.dart';

VideoPlayerController? _ringController;
VideoPlayerController? _sfxController;
Timer? _sfxCleanupTimer;
int _ringToken = 0;
int _sfxToken = 0;

Future<File?> _ensureWavFile(String name, Uint8List? bytes) async {
  if (bytes == null) return null;
  final file = File('${Directory.systemTemp.path}/$name.wav');
  if (!await file.exists() || await file.length() != bytes.length) {
    await file.writeAsBytes(bytes, flush: true);
  }
  return file;
}

Future<void> _disposeRingController() async {
  final ctrl = _ringController;
  _ringController = null;
  if (ctrl != null) {
    try {
      await ctrl.pause();
      await ctrl.dispose();
    } catch (_) {}
  }
}

Future<void> _disposeSfxController() async {
  _sfxCleanupTimer?.cancel();
  _sfxCleanupTimer = null;
  final ctrl = _sfxController;
  _sfxController = null;
  if (ctrl != null) {
    try {
      await ctrl.pause();
      await ctrl.dispose();
    } catch (_) {}
  }
}

void startRingtone([CallRingtone? preset]) {
  final active = preset ?? SoundPreferences.callRingtone;
  stopRingtone();
  if (active == CallRingtone.silent) return;

  final token = ++_ringToken;
  unawaited(() async {
    try {
      final file = await _ensureWavFile(
        'watchy_call_${active.id}',
        WavSynthesizer.buildCallRingtoneWav(active),
      );
      if (file == null || token != _ringToken) return;

      final ctrl = VideoPlayerController.file(
        file,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      await ctrl.initialize();
      if (token != _ringToken) {
        await ctrl.dispose();
        return;
      }
      _ringController = ctrl;
      await ctrl.setLooping(true);
      await ctrl.setVolume(1.0);
      await ctrl.play();
    } catch (_) {}
  }());
}

void stopRingtone() {
  _ringToken++;
  unawaited(_disposeRingController());
}

void previewCallRingtone(CallRingtone preset) {
  stopRingtone();
  if (preset == CallRingtone.silent) return;
  _playOneShot(
    'watchy_call_${preset.id}',
    WavSynthesizer.buildCallRingtoneWav(preset),
    cleanupDelay: const Duration(milliseconds: 2200),
  );
}

void playMessageSound([MessageSound? preset]) {
  final active = preset ?? SoundPreferences.messageSound;
  if (active == MessageSound.silent) return;
  _playOneShot(
    'watchy_msg_${active.id}',
    WavSynthesizer.buildMessageSoundWav(active),
    cleanupDelay: const Duration(milliseconds: 800),
  );
}

void previewMessageSound(MessageSound preset) => playMessageSound(preset);

void playReactionSound(String emoji) {
  final safeKey = emoji.codeUnits.join('_');
  _playOneShot(
    'watchy_react_$safeKey',
    WavSynthesizer.buildReactionSoundWav(emoji),
    cleanupDelay: const Duration(milliseconds: 700),
  );
}

void _playOneShot(
  String cacheName,
  Uint8List? bytes, {
  required Duration cleanupDelay,
}) {
  if (bytes == null) return;
  final token = ++_sfxToken;
  unawaited(() async {
    try {
      await _disposeSfxController();
      final file = await _ensureWavFile(cacheName, bytes);
      if (file == null || token != _sfxToken) return;

      final ctrl = VideoPlayerController.file(
        file,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      await ctrl.initialize();
      if (token != _sfxToken) {
        await ctrl.dispose();
        return;
      }
      _sfxController = ctrl;
      await ctrl.setLooping(false);
      await ctrl.setVolume(1.0);
      await ctrl.play();

      _sfxCleanupTimer = Timer(cleanupDelay, () {
        if (token == _sfxToken) {
          unawaited(_disposeSfxController());
        }
      });
    } catch (_) {}
  }());
}
