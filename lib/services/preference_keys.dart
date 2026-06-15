/// SharedPreferences key constants for EventFlow.
/// Always reference these instead of hardcoded strings.
class PreferenceKeys {
  PreferenceKeys._();

  // ── Authentication & session ──────────────────────────────────────────────
  static const String isLoggedIn = 'is_logged_in';
  static const String userId = 'user_id';
  static const String userEmail = 'user_email';
  static const String userFullName = 'user_full_name';
  static const String userRole = 'user_role';
  static const String profileImageUrl = 'profile_image_url';

  // ── Event selection ─────────────────────────────────────────────────────────
  static const String selectedEventId = 'selected_event_id';

  // ── Onboarding ──────────────────────────────────────────────────────────────
  static const String onboardingCompleted = 'onboarding_completed';

  // ── Theme ─────────────────────────────────────────────────────────────────
  /// Preferred theme: `light`, `dark`, or `system`.
  static const String themeMode = 'theme_mode';

  /// Legacy boolean kept for backward compatibility with older installs.
  static const String isDarkMode = 'isDarkMode';

  // ── Notification preferences ────────────────────────────────────────────────
  static const String taskReminders = 'taskReminders';
  static const String rsvpAlerts = 'rsvpAlerts';
  static const String pushNotifications = 'pushNotifications';
  static const String emailSummaries = 'emailSummaries';
  static const String busyMode = 'busyMode';

  // ── App settings ──────────────────────────────────────────────────────────
  static const String language = 'language';
  static const String defaultEventType = 'defaultEventType';
  static const String budgetCurrency = 'budgetCurrency';

  /// Keys removed when the user logs out (session + synced user settings).
  static const List<String> logoutKeys = [
    isLoggedIn,
    userId,
    userEmail,
    userFullName,
    userRole,
    profileImageUrl,
    selectedEventId,
    taskReminders,
    rsvpAlerts,
    pushNotifications,
    emailSummaries,
    busyMode,
    defaultEventType,
    budgetCurrency,
  ];
}
