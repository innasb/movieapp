import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Handles Firebase authentication for Watch Together feature.
/// Supports both anonymous and named users.
class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static const String _prefsKey = 'watch_display_name';
  static String? _cachedDisplayName;

  /// Cache a saved display name in memory (e.g. loaded from SharedPreferences).
  static void setCachedDisplayName(String? name) {
    final trimmed = name?.trim();
    _cachedDisplayName = (trimmed != null && trimmed.isNotEmpty) ? trimmed : null;
  }

  /// Ensure user is authenticated (anonymous if no account).
  static Future<User> ensureAuthenticated() async {
    User user;
    if (_auth.currentUser != null) {
      user = _auth.currentUser!;
    } else {
      final credential = await _auth.signInAnonymously();
      user = credential.user!;
    }

    // Sync locally saved username to FirebaseAuth user if needed
    if (_cachedDisplayName == null) {
      final saved = await getSavedDisplayName();
      setCachedDisplayName(saved);
    }
    if (_cachedDisplayName != null &&
        user.displayName != _cachedDisplayName) {
      await user.updateDisplayName(_cachedDisplayName);
    }
    return user;
  }

  /// Current user UID, or empty string if not authenticated.
  static String get currentUid => _auth.currentUser?.uid ?? '';

  /// Current display name, preferring the user-configured username,
  /// then FirebaseAuth displayName, falling back to a generated name.
  static String get displayName {
    if (_cachedDisplayName != null && _cachedDisplayName!.isNotEmpty) {
      return _cachedDisplayName!;
    }
    final user = _auth.currentUser;
    if (user != null && user.displayName != null && user.displayName!.isNotEmpty) {
      return user.displayName!;
    }
    // Generate a short name from UID
    final uid = currentUid;
    if (uid.isEmpty) return 'Watcher';
    return 'Watcher #${uid.substring(0, 4).toUpperCase()}';
  }

  /// Update the user's display name.
  static Future<void> updateDisplayName(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    _cachedDisplayName = trimmed;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, trimmed);
    await _auth.currentUser?.updateDisplayName(trimmed);
  }

  /// Get saved display name from local storage.
  static Future<String?> getSavedDisplayName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefsKey);
  }

  /// Check if user is authenticated.
  static bool get isAuthenticated => _auth.currentUser != null;
}
