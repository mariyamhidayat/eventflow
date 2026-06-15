import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_theme_preference.dart';
import '../models/cached_user_profile.dart';
import 'preference_keys.dart';

/// Centralized SharedPreferences access for EventFlow.
///
/// Use [PreferencesService.init] once at app startup, then read via
/// [PreferencesService.instance] anywhere in the app.
class PreferencesService {
  PreferencesService._();

  static PreferencesService? _instance;

  /// Singleton instance. Call [init] before first use.
  static PreferencesService get instance {
    final service = _instance;
    if (service == null) {
      throw StateError(
        'PreferencesService not initialized. Call PreferencesService.init() '
        'in main() before runApp().',
      );
    }
    return service;
  }

  /// Initializes the singleton and loads SharedPreferences.
  static Future<PreferencesService> init() async {
    if (_instance != null) {
      await _instance!._ensureReady();
      return _instance!;
    }
    final service = PreferencesService._();
    await service._ensureReady();
    _instance = service;
    return service;
  }

  SharedPreferences? _prefs;

  // In-memory cache to avoid repeated disk reads during a session.
  bool? _cachedIsLoggedIn;
  String? _cachedUserId;
  String? _cachedSelectedEventId;
  AppThemePreference? _cachedThemeMode;
  bool? _cachedOnboardingCompleted;

  Future<void> _ensureReady() async {
    _prefs ??= await SharedPreferences.getInstance();
    _hydrateCacheFromDisk();
  }

  SharedPreferences get _store {
    final prefs = _prefs;
    if (prefs == null) {
      throw StateError('PreferencesService used before initialization.');
    }
    return prefs;
  }

  /// Loads hot values into memory once per session / init.
  void _hydrateCacheFromDisk() {
    try {
      _cachedIsLoggedIn = _store.getBool(PreferenceKeys.isLoggedIn);
      _cachedUserId = _store.getString(PreferenceKeys.userId);
      _cachedSelectedEventId = _store.getString(PreferenceKeys.selectedEventId);
      _cachedOnboardingCompleted =
          _store.getBool(PreferenceKeys.onboardingCompleted);
      _cachedThemeMode = _readThemeModeFromDisk();
    } catch (e, stack) {
      debugPrint('PreferencesService cache hydrate failed: $e\n$stack');
    }
  }

  AppThemePreference _readThemeModeFromDisk() {
    final stored = _store.getString(PreferenceKeys.themeMode);
    if (stored != null) {
      return AppThemePreference.fromStorage(stored);
    }
    final legacyDark = _store.getBool(PreferenceKeys.isDarkMode);
    if (legacyDark != null) {
      return AppThemePreference.fromLegacyDarkFlag(legacyDark);
    }
    return AppThemePreference.system;
  }

  // ── Generic helpers ───────────────────────────────────────────────────────

  /// Writes a bool only when the value changed (fewer disk writes).
  Future<bool> _setBoolIfChanged(String key, bool value) async {
    try {
      if (_store.getBool(key) == value) return true;
      return await _store.setBool(key, value);
    } catch (e, stack) {
      debugPrint('PreferencesService setBool($key) failed: $e\n$stack');
      return false;
    }
  }

  /// Writes a string only when the value changed.
  Future<bool> _setStringIfChanged(String key, String value) async {
    try {
      if (_store.getString(key) == value) return true;
      return await _store.setString(key, value);
    } catch (e, stack) {
      debugPrint('PreferencesService setString($key) failed: $e\n$stack');
      return false;
    }
  }

  /// Removes a single key safely.
  Future<bool> clearKey(String key) async {
    try {
      final removed = await _store.remove(key);
      _invalidateCacheForKey(key);
      return removed;
    } catch (e, stack) {
      debugPrint('PreferencesService clearKey($key) failed: $e\n$stack');
      return false;
    }
  }

  /// Removes multiple keys in one operation.
  Future<void> clearKeys(Iterable<String> keys) async {
    try {
      for (final key in keys) {
        await _store.remove(key);
        _invalidateCacheForKey(key);
      }
    } catch (e, stack) {
      debugPrint('PreferencesService clearKeys failed: $e\n$stack');
    }
  }

  void _invalidateCacheForKey(String key) {
    switch (key) {
      case PreferenceKeys.isLoggedIn:
        _cachedIsLoggedIn = null;
      case PreferenceKeys.userId:
        _cachedUserId = null;
      case PreferenceKeys.selectedEventId:
        _cachedSelectedEventId = null;
      case PreferenceKeys.onboardingCompleted:
        _cachedOnboardingCompleted = null;
      case PreferenceKeys.themeMode:
      case PreferenceKeys.isDarkMode:
        _cachedThemeMode = null;
    }
  }

  // ── Login status ──────────────────────────────────────────────────────────

  /// Whether the user is marked as logged in locally.
  bool get isLoggedIn => _cachedIsLoggedIn ?? _store.getBool(PreferenceKeys.isLoggedIn) ?? false;

  /// Persists login status (typically after Firebase Auth succeeds).
  Future<bool> saveLoginStatus(bool isLoggedIn) async {
    _cachedIsLoggedIn = isLoggedIn;
    return _setBoolIfChanged(PreferenceKeys.isLoggedIn, isLoggedIn);
  }

  // ── User identity & profile cache ─────────────────────────────────────────

  /// Saves Firebase UID locally for quick session restore checks.
  Future<bool> saveUserId(String userId) async {
    _cachedUserId = userId;
    return _setStringIfChanged(PreferenceKeys.userId, userId);
  }

  /// Returns cached UID or null when absent.
  String? getUserId() {
    return _cachedUserId ?? _store.getString(PreferenceKeys.userId);
  }

  /// Stores basic profile fields used before Firestore responds.
  Future<void> saveUserProfile({
    required String userId,
    required String email,
    required String fullName,
    required String role,
    String? profileImageUrl,
  }) async {
    try {
      await Future.wait([
        saveUserId(userId),
        _setStringIfChanged(PreferenceKeys.userEmail, email),
        _setStringIfChanged(PreferenceKeys.userFullName, fullName),
        _setStringIfChanged(PreferenceKeys.userRole, role),
        if (profileImageUrl != null && profileImageUrl.isNotEmpty)
          _setStringIfChanged(PreferenceKeys.profileImageUrl, profileImageUrl)
        else
          _store.remove(PreferenceKeys.profileImageUrl),
      ]);
    } catch (e, stack) {
      debugPrint('PreferencesService saveUserProfile failed: $e\n$stack');
    }
  }

  /// Reads cached profile information from disk.
  CachedUserProfile? getUserProfile() {
    try {
      final id = getUserId();
      if (id == null || id.isEmpty) return null;
      return CachedUserProfile(
        userId: id,
        email: _store.getString(PreferenceKeys.userEmail) ?? '',
        fullName: _store.getString(PreferenceKeys.userFullName) ?? '',
        role: _store.getString(PreferenceKeys.userRole) ?? 'Organizer',
        profileImageUrl: _store.getString(PreferenceKeys.profileImageUrl),
      );
    } catch (e, stack) {
      debugPrint('PreferencesService getUserProfile failed: $e\n$stack');
      return null;
    }
  }

  // ── Selected event ────────────────────────────────────────────────────────

  /// Persists the active event id (only writes when changed).
  Future<bool> saveSelectedEventId(String? eventId) async {
    try {
      if (eventId == null || eventId.isEmpty) {
        _cachedSelectedEventId = null;
        return await _store.remove(PreferenceKeys.selectedEventId);
      }
      _cachedSelectedEventId = eventId;
      return _setStringIfChanged(PreferenceKeys.selectedEventId, eventId);
    } catch (e, stack) {
      debugPrint('PreferencesService saveSelectedEventId failed: $e\n$stack');
      return false;
    }
  }

  /// Returns last selected event id, if any.
  String? getSelectedEventId() {
    return _cachedSelectedEventId ?? _store.getString(PreferenceKeys.selectedEventId);
  }

  // ── Notification preferences ────────────────────────────────────────────────

  /// Reads all notification-related toggles at once (single disk pass).
  NotificationPreferences getNotificationPreferences() {
    try {
      return NotificationPreferences(
        taskReminders: _store.getBool(PreferenceKeys.taskReminders) ?? true,
        rsvpAlerts: _store.getBool(PreferenceKeys.rsvpAlerts) ?? true,
        pushNotifications: _store.getBool(PreferenceKeys.pushNotifications) ?? true,
        emailSummaries: _store.getBool(PreferenceKeys.emailSummaries) ?? false,
        busyMode: _store.getBool(PreferenceKeys.busyMode) ?? false,
      );
    } catch (e, stack) {
      debugPrint(
        'PreferencesService getNotificationPreferences failed: $e\n$stack',
      );
      return const NotificationPreferences();
    }
  }

  /// Saves notification toggles in one batch (skips unchanged values).
  Future<void> saveNotificationPreferences(NotificationPreferences prefs) async {
    try {
      await Future.wait([
        _setBoolIfChanged(PreferenceKeys.taskReminders, prefs.taskReminders),
        _setBoolIfChanged(PreferenceKeys.rsvpAlerts, prefs.rsvpAlerts),
        _setBoolIfChanged(
          PreferenceKeys.pushNotifications,
          prefs.pushNotifications,
        ),
        _setBoolIfChanged(PreferenceKeys.emailSummaries, prefs.emailSummaries),
        _setBoolIfChanged(PreferenceKeys.busyMode, prefs.busyMode),
      ]);
    } catch (e, stack) {
      debugPrint(
        'PreferencesService saveNotificationPreferences failed: $e\n$stack',
      );
    }
  }

  // ── Theme ─────────────────────────────────────────────────────────────────

  /// Current theme preference (`light`, `dark`, or `system`).
  AppThemePreference getThemePreference() {
    return _cachedThemeMode ?? _readThemeModeFromDisk();
  }

  /// Saves theme preference and keeps legacy bool in sync for older code paths.
  Future<void> saveThemePreference(AppThemePreference preference) async {
    try {
      _cachedThemeMode = preference;
      await Future.wait([
        _setStringIfChanged(PreferenceKeys.themeMode, preference.storageValue),
        _setBoolIfChanged(
          PreferenceKeys.isDarkMode,
          preference == AppThemePreference.dark,
        ),
      ]);
    } catch (e, stack) {
      debugPrint('PreferencesService saveThemePreference failed: $e\n$stack');
    }
  }

  // ── Onboarding ────────────────────────────────────────────────────────────

  /// Whether first-run onboarding has been completed on this device.
  bool isOnboardingCompleted() {
    return _cachedOnboardingCompleted ??
        _store.getBool(PreferenceKeys.onboardingCompleted) ??
        false;
  }

  /// Marks onboarding as finished.
  Future<bool> setOnboardingCompleted(bool completed) async {
    _cachedOnboardingCompleted = completed;
    return _setBoolIfChanged(PreferenceKeys.onboardingCompleted, completed);
  }

  // ── App settings (language / defaults) ────────────────────────────────────

  /// Reads app-level settings stored locally.
  AppSettingsPreferences getAppSettings() {
    try {
      return AppSettingsPreferences(
        language: _store.getString(PreferenceKeys.language) ?? 'English',
        defaultEventType:
            _store.getString(PreferenceKeys.defaultEventType) ?? 'Corporate',
        budgetCurrency:
            _store.getString(PreferenceKeys.budgetCurrency) ?? r'USD ($)',
      );
    } catch (e, stack) {
      debugPrint('PreferencesService getAppSettings failed: $e\n$stack');
      return const AppSettingsPreferences();
    }
  }

  /// Persists app-level settings, skipping unchanged values.
  Future<void> saveAppSettings(AppSettingsPreferences settings) async {
    try {
      await Future.wait([
        _setStringIfChanged(PreferenceKeys.language, settings.language),
        _setStringIfChanged(
          PreferenceKeys.defaultEventType,
          settings.defaultEventType,
        ),
        _setStringIfChanged(
          PreferenceKeys.budgetCurrency,
          settings.budgetCurrency,
        ),
      ]);
    } catch (e, stack) {
      debugPrint('PreferencesService saveAppSettings failed: $e\n$stack');
    }
  }

  // ── Session helpers ───────────────────────────────────────────────────────

  /// Saves auth session after a successful login/sign-up.
  Future<void> persistAuthSession({
    required String userId,
    required String email,
    required String fullName,
    required String role,
    String? profileImageUrl,
  }) async {
    await saveLoginStatus(true);
    await saveUserProfile(
      userId: userId,
      email: email,
      fullName: fullName,
      role: role,
      profileImageUrl: profileImageUrl,
    );
  }

  /// Clears user/session keys on logout. Device theme, language, and
  /// onboarding status are kept so the next user gets sensible defaults.
  Future<void> clearOnLogout() async {
    await clearKeys(PreferenceKeys.logoutKeys);
    _cachedIsLoggedIn = false;
    _cachedUserId = null;
    _cachedSelectedEventId = null;
  }

  /// Wipes every preference key (use with care).
  Future<void> clearAll() async {
    try {
      await _store.clear();
      _cachedIsLoggedIn = null;
      _cachedUserId = null;
      _cachedSelectedEventId = null;
      _cachedThemeMode = null;
      _cachedOnboardingCompleted = null;
    } catch (e, stack) {
      debugPrint('PreferencesService clearAll failed: $e\n$stack');
    }
  }
}

/// Notification toggle values mirrored in Firestore user settings.
class NotificationPreferences {
  final bool taskReminders;
  final bool rsvpAlerts;
  final bool pushNotifications;
  final bool emailSummaries;
  final bool busyMode;

  const NotificationPreferences({
    this.taskReminders = true,
    this.rsvpAlerts = true,
    this.pushNotifications = true,
    this.emailSummaries = false,
    this.busyMode = false,
  });
}

/// Non-auth app settings cached locally.
class AppSettingsPreferences {
  final String language;
  final String defaultEventType;
  final String budgetCurrency;

  const AppSettingsPreferences({
    this.language = 'English',
    this.defaultEventType = 'Corporate',
    this.budgetCurrency = r'USD ($)',
  });
}
