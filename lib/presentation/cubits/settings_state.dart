import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

class SettingsState extends Equatable {
  final ThemeMode themeMode;
  final Locale locale;
  final bool notificationsEnabled;
  final String username;

  const SettingsState({
    required this.themeMode,
    required this.locale,
    required this.notificationsEnabled,
    required this.username,
  });

  factory SettingsState.initial() {
    return const SettingsState(
      themeMode: ThemeMode.dark,
      locale: Locale('en'),
      notificationsEnabled: true,
      username: '',
    );
  }

  SettingsState copyWith({
    ThemeMode? themeMode,
    Locale? locale,
    bool? notificationsEnabled,
    String? username,
  }) {
    return SettingsState(
      themeMode: themeMode ?? this.themeMode,
      locale: locale ?? this.locale,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      username: username ?? this.username,
    );
  }

  @override
  List<Object?> get props => [themeMode, locale, notificationsEnabled, username];
}
