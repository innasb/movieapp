import 'package:flutter/services.dart';
import 'sound_presets.dart';

void startRingtone([CallRingtone? preset]) {
  final active = preset ?? SoundPreferences.callRingtone;
  if (active == CallRingtone.silent) return;
  SystemSound.play(SystemSoundType.alert).catchError((_) {});
}

void stopRingtone() {}

void previewCallRingtone(CallRingtone preset) {
  if (preset == CallRingtone.silent) return;
  SystemSound.play(SystemSoundType.alert).catchError((_) {});
}

void playMessageSound([MessageSound? preset]) {
  final active = preset ?? SoundPreferences.messageSound;
  if (active == MessageSound.silent) return;
  SystemSound.play(SystemSoundType.alert).catchError((_) {});
}

void previewMessageSound(MessageSound preset) => playMessageSound(preset);

void playReactionSound(String emoji) {
  SystemSound.play(SystemSoundType.click).catchError((_) {});
}
