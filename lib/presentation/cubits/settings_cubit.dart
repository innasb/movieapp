import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/utils/auth_service.dart';
import '../../core/utils/sound_presets.dart';
import 'settings_state.dart';

class SettingsCubit extends Cubit<SettingsState> {
  final SharedPreferences _prefs;

  SettingsCubit(this._prefs) : super(SettingsState.initial()) {
    _loadSettings();
  }

  void _loadSettings() {
    final isDarkMode = _prefs.getBool('isDarkMode') ?? true;
    final languageCode = _prefs.getString('languageCode') ?? 'en';
    final notifications = _prefs.getBool('notificationsEnabled') ?? true;
    final username = _prefs.getString('watch_display_name') ?? '';
    final callRingtone =
        CallRingtone.fromId(_prefs.getString('call_ringtone'));
    final messageSound =
        MessageSound.fromId(_prefs.getString('message_sound'));

    if (username.isNotEmpty) {
      AuthService.setCachedDisplayName(username);
    }
    SoundPreferences.callRingtone = callRingtone;
    SoundPreferences.messageSound = messageSound;

    emit(
      state.copyWith(
        themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
        locale: Locale(languageCode),
        notificationsEnabled: notifications,
        username: username,
        callRingtone: callRingtone,
        messageSound: messageSound,
      ),
    );
  }

  Future<void> updateThemeMode(bool isDark) async {
    await _prefs.setBool('isDarkMode', isDark);
    emit(state.copyWith(themeMode: isDark ? ThemeMode.dark : ThemeMode.light));
  }

  Future<void> updateLocale(Locale locale) async {
    await _prefs.setString('languageCode', locale.languageCode);
    emit(state.copyWith(locale: locale));
  }

  Future<void> updateNotifications(bool enabled) async {
    await _prefs.setBool('notificationsEnabled', enabled);
    emit(state.copyWith(notificationsEnabled: enabled));
  }

  Future<void> updateUsername(String username) async {
    final trimmed = username.trim();
    if (trimmed.isEmpty) return;
    await AuthService.updateDisplayName(trimmed);
    emit(state.copyWith(username: trimmed));
  }

  Future<void> updateCallRingtone(CallRingtone ringtone) async {
    SoundPreferences.callRingtone = ringtone;
    await _prefs.setString('call_ringtone', ringtone.id);
    emit(state.copyWith(callRingtone: ringtone));
  }

  Future<void> updateMessageSound(MessageSound sound) async {
    SoundPreferences.messageSound = sound;
    await _prefs.setString('message_sound', sound.id);
    emit(state.copyWith(messageSound: sound));
  }
}
