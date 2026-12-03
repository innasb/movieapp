import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_service.dart';
import '../../core/utils/ringtone.dart';
import '../../core/utils/sound_presets.dart';
import '../cubits/settings_cubit.dart';
import '../cubits/settings_state.dart';
import '../cubits/wishlist_cubit.dart';
import '../cubits/wishlist_state.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, SettingsState>(
      builder: (context, state) {
        final isDarkMode = state.themeMode == ThemeMode.dark;

        return Scaffold(
          appBar: AppBar(
            title: Text(
              'settings'.tr(),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              _buildSectionHeader(context, 'preferences'.tr()),
              _buildSettingsTile(
                context,
                icon: Icons.dark_mode,
                title: isDarkMode ? 'dark_mode'.tr() : 'light_mode'.tr(),
                trailing: Switch(
                  value: isDarkMode,
                  activeColor: AppTheme.accent(context),
                  onChanged: (val) {
                    context.read<SettingsCubit>().updateThemeMode(val);
                  },
                ),
              ),
              _buildSettingsTile(
                context,
                icon: Icons.notifications,
                title: 'notifications'.tr(),
                trailing: Switch(
                  value: state.notificationsEnabled,
                  activeColor: AppTheme.accent(context),
                  onChanged: (val) {
                    context.read<SettingsCubit>().updateNotifications(val);
                  },
                ),
              ),
              _buildSettingsTile(
                context,
                icon: Icons.ring_volume,
                title: 'Call Ringtone',
                subtitle: state.callRingtone.label,
                onTap: () => _showSoundPicker<CallRingtone>(
                  context,
                  title: 'Call Ringtone',
                  options: CallRingtone.values,
                  selected: state.callRingtone,
                  labelOf: (e) => e.label,
                  onPreview: previewCallRingtone,
                  onSelected: (val) =>
                      context.read<SettingsCubit>().updateCallRingtone(val),
                ),
              ),
              _buildSettingsTile(
                context,
                icon: Icons.music_note,
                title: 'Message Sound',
                subtitle: state.messageSound.label,
                onTap: () => _showSoundPicker<MessageSound>(
                  context,
                  title: 'Message Sound',
                  options: MessageSound.values,
                  selected: state.messageSound,
                  labelOf: (e) => e.label,
                  onPreview: previewMessageSound,
                  onSelected: (val) =>
                      context.read<SettingsCubit>().updateMessageSound(val),
                ),
              ),
              _buildSettingsTile(
                context,
                icon: Icons.language,
                title: 'language'.tr(),
                trailing: DropdownButton<String>(
                  value: context.locale.languageCode,
                  icon: const Icon(Icons.arrow_drop_down, color: Colors.grey),
                  underline: const SizedBox(),
                  style: TextStyle(
                    color: Theme.of(context).textTheme.bodyLarge?.color,
                    fontWeight: FontWeight.w500,
                  ),
                  dropdownColor: Theme.of(context).scaffoldBackgroundColor,
                  onChanged: (String? newValue) {
                    if (newValue != null) {
                      context.setLocale(Locale(newValue));
                      context.read<SettingsCubit>().updateLocale(
                        Locale(newValue),
                      );
                    }
                  },
                  items: const [
                    DropdownMenuItem(value: 'en', child: Text('English')),
                    DropdownMenuItem(value: 'ar', child: Text('العربية')),
                    DropdownMenuItem(value: 'fr', child: Text('Français')),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _buildSectionHeader(context, 'account'.tr()),
              BlocBuilder<WishlistCubit, WishlistState>(
                builder: (context, wishlistState) {
                  final count = wishlistState.items.length;
                  return _buildSettingsTile(
                    context,
                    icon: Icons.bookmark_rounded,
                    title: 'wishlist'.tr(),
                    subtitle: count > 0 ? '$count' : null,
                    trailing: Icon(
                      Icons.chevron_right,
                      color: AppTheme.textSecondary(context),
                    ),
                    onTap: () => context.push('/settings/wishlist'),
                  );
                },
              ),
              _buildSettingsTile(
                context,
                title: 'username'.tr(),
                subtitle: state.username.isNotEmpty
                    ? state.username
                    : AuthService.displayName,
                onTap: () => _showUsernameDialog(
                  context,
                  state.username.isNotEmpty
                      ? state.username
                      : AuthService.displayName,
                ),
              ),
              _buildSettingsTile(
                context,
                icon: Icons.person,
                title: 'edit_profile'.tr(),
              ),
              _buildSettingsTile(
                context,
                icon: Icons.security,
                title: 'security'.tr(),
              ),
              const SizedBox(height: 32),
              Divider(color: Theme.of(context).dividerColor.withOpacity(0.2)),
              const SizedBox(height: 16),
              _buildSectionHeader(context, 'info'.tr()),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFD4A843).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFD4A843).withOpacity(0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.code, color: AppTheme.accentText(context), size: 32),
                    const SizedBox(width: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'developed_by'.tr(),
                          style: TextStyle(
                            color: Theme.of(context).textTheme.bodyLarge?.color,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'version'.tr(),
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).textTheme.bodyMedium?.color,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16, top: 8),
      child: Text(
        title,
        style: TextStyle(
          color: AppTheme.accentText(context),
          fontSize: 14,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Future<void> _showSoundPicker<T>(
    BuildContext context, {
    required String title,
    required List<T> options,
    required T selected,
    required String Function(T) labelOf,
    required void Function(T) onPreview,
    required Future<void> Function(T) onSelected,
  }) async {
    final accent = AppTheme.accent(context);
    final chosen = await showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              ...options.map((option) {
                final isSelected = option == selected;
                return ListTile(
                  leading: Icon(
                    isSelected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: isSelected ? accent : Colors.grey,
                  ),
                  title: Text(labelOf(option)),
                  trailing: IconButton(
                    icon: Icon(Icons.play_arrow_rounded, color: accent),
                    tooltip: 'Preview',
                    onPressed: () => onPreview(option),
                  ),
                  onTap: () {
                    onPreview(option);
                    Navigator.of(sheetCtx).pop(option);
                  },
                );
              }),
              const SizedBox(height: 12),
            ],
          ),
          ),
        );
      },
    );

    if (chosen != null && context.mounted) {
      await onSelected(chosen);
    }
  }

  Future<void> _showUsernameDialog(
    BuildContext context,
    String currentUsername,
  ) async {
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => _UsernameDialog(initialUsername: currentUsername),
    );
    if (saved != null && context.mounted) {
      await context.read<SettingsCubit>().updateUsername(saved);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('username_updated'.tr())),
        );
      }
    }
  }

  Widget _buildSettingsTile(
    BuildContext context, {
    IconData? icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B2B2B) : AppTheme.lightSurfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: isDark
            ? null
            : Border.all(color: AppTheme.lightOutlineVariant),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: onTap,
          leading: icon != null
              ? Icon(
                  icon,
                  color: isDark ? Colors.white70 : AppTheme.lightOnSurfaceVariant,
                )
              : const SizedBox(width: 24),
          title: Text(
            title,
            style: TextStyle(
              color: isDark ? Colors.white : AppTheme.lightOnSurface,
              fontWeight: FontWeight.w500,
            ),
          ),
          subtitle: subtitle != null
              ? Text(
                  subtitle,
                  style: TextStyle(
                    color: isDark ? Colors.white60 : AppTheme.lightOnSurfaceVariant,
                    fontSize: 13,
                  ),
                )
              : null,
          trailing:
              trailing ??
              Icon(
                Icons.chevron_right,
                color: isDark ? Colors.white54 : AppTheme.lightOutline,
              ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}

class _UsernameDialog extends StatefulWidget {
  final String initialUsername;

  const _UsernameDialog({required this.initialUsername});

  @override
  State<_UsernameDialog> createState() => _UsernameDialogState();
}

class _UsernameDialogState extends State<_UsernameDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialUsername);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _controller.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _errorText = 'username_empty_error'.tr());
      return;
    }
    Navigator.of(context).pop(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('username'.tr()),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 24,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          hintText: 'enter_username'.tr(),
          errorText: _errorText,
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('cancel'.tr()),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFD4A843),
            foregroundColor: Colors.white,
          ),
          onPressed: _submit,
          child: Text('save'.tr()),
        ),
      ],
    );
  }
}
