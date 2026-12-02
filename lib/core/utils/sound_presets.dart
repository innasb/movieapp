/// Available call ringtone presets.
enum CallRingtone {
  classic('classic', 'Classic Ring'),
  chime('chime', 'Soft Chime'),
  pulse('pulse', 'Digital Pulse'),
  retro('retro', 'Retro Bell'),
  silent('silent', 'Silent');

  final String id;
  final String label;
  const CallRingtone(this.id, this.label);

  static CallRingtone fromId(String? id) {
    return CallRingtone.values.firstWhere(
      (e) => e.id == id,
      orElse: () => CallRingtone.classic,
    );
  }
}

/// Available incoming message sound presets.
enum MessageSound {
  chime('chime', 'Chime'),
  pop('pop', 'Soft Pop'),
  ding('ding', 'Crystal Ding'),
  doubleTap('double_tap', 'Double Tap'),
  silent('silent', 'Silent');

  final String id;
  final String label;
  const MessageSound(this.id, this.label);

  static MessageSound fromId(String? id) {
    return MessageSound.values.firstWhere(
      (e) => e.id == id,
      orElse: () => MessageSound.chime,
    );
  }
}

/// In-memory cache of the user's selected ringtone & message sound,
/// kept in sync by `SettingsCubit`.
class SoundPreferences {
  SoundPreferences._();

  static CallRingtone callRingtone = CallRingtone.classic;
  static MessageSound messageSound = MessageSound.chime;
}
