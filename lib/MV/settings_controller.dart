import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/firestore_service.dart';
import '../services/preferences_service.dart';
import '../services/location_geocoding_service.dart';
import '../models/app_theme_preference.dart';

class SettingsController extends ChangeNotifier {
  static const usdCurrency = r'USD ($)';
  static const pkrCurrency = 'PKR (₨)';
  static const currencyOptions = [usdCurrency, pkrCurrency];

  final FirestoreService _firestoreService = FirestoreService();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final PreferencesService _prefs = PreferencesService.instance;

  bool _isDarkMode = false;
  AppThemePreference _themePreference = AppThemePreference.system;
  bool _taskReminders = true;
  bool _rsvpAlerts = true;
  bool _pushNotifications = true;
  bool _emailSummaries = false;
  bool _busyMode = false;
  String _language = 'English';
  String _defaultEventType = 'Corporate';
  String _budgetCurrency = usdCurrency;

  bool get isDarkMode => _isDarkMode;
  AppThemePreference get themePreference => _themePreference;
  ThemeMode get materialThemeMode => _themePreference.materialThemeMode;
  bool get taskReminders => _taskReminders;
  bool get rsvpAlerts => _rsvpAlerts;
  bool get pushNotifications => _pushNotifications;
  bool get emailSummaries => _emailSummaries;
  bool get busyMode => _busyMode;
  String get language => _language;
  String get defaultEventType => _defaultEventType;
  String get budgetCurrency => _budgetCurrency;

  /// Symbol from settings: Dollar ($) or Rupees (₨).
  String get currencySymbol {
    if (_budgetCurrency == pkrCurrency ||
        _budgetCurrency.contains('₨') ||
        _budgetCurrency.toUpperCase().contains('PKR')) {
      return '₨';
    }
    return r'$';
  }

  String _normalizeBudgetCurrency(String value) {
    final trimmed = value.trim();
    if (trimmed.contains('₨') ||
        trimmed.toUpperCase().contains('PKR') ||
        trimmed.toLowerCase().contains('rupee')) {
      return pkrCurrency;
    }
    return usdCurrency;
  }

  /// English by default; Urdu place names only when app language is Urdu.
  String get locationGeocodingLanguage =>
      _language == 'Urdu' ? 'ur' : 'en';

  /// Loads cached preferences first, then merges Firestore when logged in.
  Future<void> init() async {
    _loadFromPreferences();
    notifyListeners();
    await initFromFirestore();
  }

  void _loadFromPreferences() {
    _themePreference = _prefs.getThemePreference();
    _isDarkMode = _themePreference.isDarkWhenResolved;

    final notifications = _prefs.getNotificationPreferences();
    _taskReminders = notifications.taskReminders;
    _rsvpAlerts = notifications.rsvpAlerts;
    _pushNotifications = notifications.pushNotifications;
    _emailSummaries = notifications.emailSummaries;
    _busyMode = notifications.busyMode;

    final appSettings = _prefs.getAppSettings();
    _language = appSettings.language;
    _defaultEventType = appSettings.defaultEventType;
    _budgetCurrency = _normalizeBudgetCurrency(appSettings.budgetCurrency);
  }

  Future<void> initFromFirestore() async {
    final User? user = _auth.currentUser;
    if (user == null) return;

    try {
      final userModel = await _firestoreService.getUser(user.uid);
      if (userModel == null) return;

      final languageChanged = _language != userModel.language;
      _isDarkMode = userModel.isDarkMode;
      _themePreference = AppThemePreference.fromLegacyDarkFlag(userModel.isDarkMode);
      _taskReminders = userModel.taskReminders;
      _rsvpAlerts = userModel.rsvpAlerts;
      _pushNotifications = userModel.pushNotifications;
      _emailSummaries = userModel.emailSummaries;
      _busyMode = userModel.busyMode;
      _language = userModel.language;
      _defaultEventType = userModel.defaultEventType;
      _budgetCurrency = _normalizeBudgetCurrency(userModel.budgetCurrency);

      if (languageChanged) {
        LocationGeocodingService.instance.clearCache();
      }

      notifyListeners();
      await _persistPrefsToDisk();
      await _prefs.saveUserProfile(
        userId: user.uid,
        email: userModel.email,
        fullName: userModel.fullName,
        role: userModel.role,
        profileImageUrl: userModel.profileImageUrl,
      );
    } catch (e) {
      debugPrint('Failed to load settings from Firestore: $e');
    }
  }

  Future<void> _persistPrefsToDisk() async {
    await Future.wait([
      _prefs.saveThemePreference(_themePreference),
      _prefs.saveNotificationPreferences(
        NotificationPreferences(
          taskReminders: _taskReminders,
          rsvpAlerts: _rsvpAlerts,
          pushNotifications: _pushNotifications,
          emailSummaries: _emailSummaries,
          busyMode: _busyMode,
        ),
      ),
      _prefs.saveAppSettings(
        AppSettingsPreferences(
          language: _language,
          defaultEventType: _defaultEventType,
          budgetCurrency: _budgetCurrency,
        ),
      ),
    ]);
  }

  Future<void> _syncToFirestore(Map<String, dynamic> data) async {
    final User? user = _auth.currentUser;
    if (user != null) {
      try {
        await _firestoreService.updateUser(user.uid, data);
      } catch (e) {
        debugPrint('Failed to sync setting to Firestore: $e');
      }
    }
  }

  Future<void> setThemePreference(AppThemePreference preference) async {
    _themePreference = preference;
    _isDarkMode = preference.isDarkWhenResolved;
    LocationGeocodingService.instance.clearCache();
    notifyListeners();
    await _prefs.saveThemePreference(preference);
    await _syncToFirestore({'isDarkMode': _isDarkMode});
  }

  Future<void> toggleDarkMode(bool value) async {
    await setThemePreference(
      value ? AppThemePreference.dark : AppThemePreference.light,
    );
  }

  Future<void> toggleTaskReminders(bool value) async {
    _taskReminders = value;
    notifyListeners();
    await _prefs.saveNotificationPreferences(
      NotificationPreferences(
        taskReminders: value,
        rsvpAlerts: _rsvpAlerts,
        pushNotifications: _pushNotifications,
        emailSummaries: _emailSummaries,
        busyMode: _busyMode,
      ),
    );
    await _syncToFirestore({'taskReminders': value});
  }

  Future<void> toggleRsvpAlerts(bool value) async {
    _rsvpAlerts = value;
    notifyListeners();
    await _prefs.saveNotificationPreferences(
      NotificationPreferences(
        taskReminders: _taskReminders,
        rsvpAlerts: value,
        pushNotifications: _pushNotifications,
        emailSummaries: _emailSummaries,
        busyMode: _busyMode,
      ),
    );
    await _syncToFirestore({'rsvpAlerts': value});
  }

  Future<void> togglePushNotifications(bool value) async {
    _pushNotifications = value;
    notifyListeners();
    await _prefs.saveNotificationPreferences(
      NotificationPreferences(
        taskReminders: _taskReminders,
        rsvpAlerts: _rsvpAlerts,
        pushNotifications: value,
        emailSummaries: _emailSummaries,
        busyMode: _busyMode,
      ),
    );
    await _syncToFirestore({'pushNotifications': value});
  }

  Future<void> toggleEmailSummaries(bool value) async {
    _emailSummaries = value;
    notifyListeners();
    await _prefs.saveNotificationPreferences(
      NotificationPreferences(
        taskReminders: _taskReminders,
        rsvpAlerts: _rsvpAlerts,
        pushNotifications: _pushNotifications,
        emailSummaries: value,
        busyMode: _busyMode,
      ),
    );
    await _syncToFirestore({'emailSummaries': value});
  }

  Future<void> toggleBusyMode(bool value) async {
    _busyMode = value;
    notifyListeners();
    await _prefs.saveNotificationPreferences(
      NotificationPreferences(
        taskReminders: _taskReminders,
        rsvpAlerts: _rsvpAlerts,
        pushNotifications: _pushNotifications,
        emailSummaries: _emailSummaries,
        busyMode: value,
      ),
    );
    await _syncToFirestore({'busyMode': value});
  }

  Future<void> setLanguage(String value) async {
    _language = value;
    LocationGeocodingService.instance.clearCache();
    notifyListeners();
    await _prefs.saveAppSettings(
      AppSettingsPreferences(
        language: value,
        defaultEventType: _defaultEventType,
        budgetCurrency: _budgetCurrency,
      ),
    );
    await _syncToFirestore({'language': value});
  }

  Future<void> setDefaultEventType(String value) async {
    _defaultEventType = value;
    notifyListeners();
    await _prefs.saveAppSettings(
      AppSettingsPreferences(
        language: _language,
        defaultEventType: value,
        budgetCurrency: _budgetCurrency,
      ),
    );
    await _syncToFirestore({'defaultEventType': value});
  }

  Future<void> setBudgetCurrency(String value) async {
    _budgetCurrency = _normalizeBudgetCurrency(value);
    notifyListeners();
    await _prefs.saveAppSettings(
      AppSettingsPreferences(
        language: _language,
        defaultEventType: _defaultEventType,
        budgetCurrency: _budgetCurrency,
      ),
    );
    await _syncToFirestore({'budgetCurrency': _budgetCurrency});
  }
}
