import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/firestore_service.dart';
import '../services/location_geocoding_service.dart';
import '../models/user_model.dart';

class SettingsController extends ChangeNotifier {
  late SharedPreferences _prefs;
  final FirestoreService _firestoreService = FirestoreService();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  bool _isDarkMode = false;
  bool _taskReminders = true;
  bool _rsvpAlerts = true;
  bool _pushNotifications = true;
  bool _emailSummaries = false;
  bool _busyMode = false;
  String _language = 'English';
  String _defaultEventType = 'Corporate';
  String _budgetCurrency = 'USD (\$)';

  bool get isDarkMode => _isDarkMode;
  bool get taskReminders => _taskReminders;
  bool get rsvpAlerts => _rsvpAlerts;
  bool get pushNotifications => _pushNotifications;
  bool get emailSummaries => _emailSummaries;
  bool get busyMode => _busyMode;
  String get language => _language;
  String get defaultEventType => _defaultEventType;
  String get budgetCurrency => _budgetCurrency;

  /// Symbol from settings dropdown (USD ($), EUR (€), etc.).
  String get currencySymbol {
    if (_budgetCurrency.contains('€')) return '€';
    if (_budgetCurrency.contains('£')) return '£';
    if (_budgetCurrency.contains('₨')) return '₨';
    return '\$';
  }

  /// English by default; Urdu place names only when app language is Urdu.
  String get locationGeocodingLanguage =>
      _language == 'Urdu' ? 'ur' : 'en';

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    
    // Default to SharedPreferences if network is slow or not logged in yet
    _isDarkMode = _prefs.getBool('isDarkMode') ?? false;
    _taskReminders = _prefs.getBool('taskReminders') ?? true;
    _rsvpAlerts = _prefs.getBool('rsvpAlerts') ?? true;
    _pushNotifications = _prefs.getBool('pushNotifications') ?? true;
    _emailSummaries = _prefs.getBool('emailSummaries') ?? false;
    _busyMode = _prefs.getBool('busyMode') ?? false;
    _language = _prefs.getString('language') ?? 'English';
    _defaultEventType = _prefs.getString('defaultEventType') ?? 'Corporate';
    _budgetCurrency = _prefs.getString('budgetCurrency') ?? 'USD (\$)';
    
    notifyListeners();
    
    // Attempt to load from Firestore and overwrite
    await initFromFirestore();
  }

  Future<void> initFromFirestore() async {
    final User? user = _auth.currentUser;
    if (user == null) return;

    try {
      final userModel = await _firestoreService.getUser(user.uid);
      if (userModel == null) return;

      final languageChanged = _language != userModel.language;
      _isDarkMode = userModel.isDarkMode;
      _taskReminders = userModel.taskReminders;
      _rsvpAlerts = userModel.rsvpAlerts;
      _pushNotifications = userModel.pushNotifications;
      _emailSummaries = userModel.emailSummaries;
      _busyMode = userModel.busyMode;
      _language = userModel.language;
      _defaultEventType = userModel.defaultEventType;
      _budgetCurrency = userModel.budgetCurrency;

      if (languageChanged) {
        LocationGeocodingService.instance.clearCache();
      }

      notifyListeners();
      _persistPrefsToDisk();
    } catch (e) {
      debugPrint('Failed to load settings from Firestore: $e');
    }
  }

  Future<void> _persistPrefsToDisk() async {
    try {
      await Future.wait([
        _prefs.setBool('isDarkMode', _isDarkMode),
        _prefs.setBool('taskReminders', _taskReminders),
        _prefs.setBool('rsvpAlerts', _rsvpAlerts),
        _prefs.setBool('pushNotifications', _pushNotifications),
        _prefs.setBool('emailSummaries', _emailSummaries),
        _prefs.setBool('busyMode', _busyMode),
        _prefs.setString('language', _language),
        _prefs.setString('defaultEventType', _defaultEventType),
        _prefs.setString('budgetCurrency', _budgetCurrency),
      ]);
    } catch (e) {
      debugPrint('Failed to persist settings prefs: $e');
    }
  }

  Future<void> _syncToFirestore(Map<String, dynamic> data) async {
    final User? user = _auth.currentUser;
    if (user != null) {
      try {
        await _firestoreService.updateUser(user.uid, data);
      } catch (e) {
        debugPrint('Failed to sync setting to Firestore: \$e');
      }
    }
  }

  Future<void> toggleDarkMode(bool value) async {
    _isDarkMode = value;
    await _prefs.setBool('isDarkMode', value);
    LocationGeocodingService.instance.clearCache();
    notifyListeners();
    await _syncToFirestore({'isDarkMode': value});
  }

  Future<void> toggleTaskReminders(bool value) async {
    _taskReminders = value;
    await _prefs.setBool('taskReminders', value);
    notifyListeners();
    await _syncToFirestore({'taskReminders': value});
  }

  Future<void> toggleRsvpAlerts(bool value) async {
    _rsvpAlerts = value;
    await _prefs.setBool('rsvpAlerts', value);
    notifyListeners();
    await _syncToFirestore({'rsvpAlerts': value});
  }

  Future<void> togglePushNotifications(bool value) async {
    _pushNotifications = value;
    await _prefs.setBool('pushNotifications', value);
    notifyListeners();
    await _syncToFirestore({'pushNotifications': value});
  }

  Future<void> toggleEmailSummaries(bool value) async {
    _emailSummaries = value;
    await _prefs.setBool('emailSummaries', value);
    notifyListeners();
    await _syncToFirestore({'emailSummaries': value});
  }

  Future<void> toggleBusyMode(bool value) async {
    _busyMode = value;
    await _prefs.setBool('busyMode', value);
    notifyListeners();
    await _syncToFirestore({'busyMode': value});
  }

  Future<void> setLanguage(String value) async {
    _language = value;
    await _prefs.setString('language', value);
    LocationGeocodingService.instance.clearCache();
    notifyListeners();
    await _syncToFirestore({'language': value});
  }

  Future<void> setDefaultEventType(String value) async {
    _defaultEventType = value;
    await _prefs.setString('defaultEventType', value);
    notifyListeners();
    await _syncToFirestore({'defaultEventType': value});
  }

  Future<void> setBudgetCurrency(String value) async {
    _budgetCurrency = value;
    await _prefs.setString('budgetCurrency', value);
    notifyListeners();
    await _syncToFirestore({'budgetCurrency': value});
  }
}
