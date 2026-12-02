import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import '../../core/utils/sound_presets.dart';

class SettingsState extends Equatable {
  final ThemeMode themeMode;
  final Locale locale;
  final bool notificationsEnabled;
  final String username;
  final CallRingtone callRingtone;
  final MessageSound messageSound;

  const SettingsState({
    required this.themeMode,
    required this.locale,
    required this.notificationsEnabled,
    required this.username,
    this.callRingtone = CallRingtone.classic,
    this.messageSound = MessageSound.chime,
  });

  factory SettingsState.initial() {
    return const SettingsState(
      themeMode: ThemeMode.dark,
      locale: Locale('en'),
      notificationsEnabled: true,
      username: '',
      callRingtone: CallRingtone.classic,
      messageSound: MessageSound.chime,
    );
  }

  SettingsState copyWith({
    ThemeMode? themeMode,
    Locale? locale,
    bool? notificationsEnabled,
    String? username,
    CallRingtone? callRingtone,
    MessageSound? messageSound,
  }) {
    return SettingsState(
      themeMode: themeMode ?? this.themeMode,
      locale: locale ?? this.locale,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      username: username ?? this.username,
      callRingtone: callRingtone ?? this.callRingtone,
      messageSound: messageSound ?? this.messageSound,
    );
  }

  @override
  List<Object?> get props => [
    themeMode,
    locale,
    notificationsEnabled,
    username,
    callRingtone,
    messageSound,
  ];
}
