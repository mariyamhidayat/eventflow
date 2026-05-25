class UserModel {
  final String uid;
  final String fullName;
  final String email;
  final String role;
  final String? profileImageUrl;
  final String? profileImageBase64;
  final bool isDarkMode;
  final bool taskReminders;
  final bool rsvpAlerts;
  final bool pushNotifications;
  final bool emailSummaries;
  final bool busyMode;
  final String language;
  final String defaultEventType;
  final String budgetCurrency;

  UserModel({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.role,
    this.profileImageUrl,
    this.profileImageBase64,
    this.isDarkMode = false,
    this.taskReminders = true,
    this.rsvpAlerts = true,
    this.pushNotifications = true,
    this.emailSummaries = false,
    this.busyMode = false,
    this.language = 'English',
    this.defaultEventType = 'Corporate',
    this.budgetCurrency = 'USD (\$)',
  });

  factory UserModel.fromJson(Map<String, dynamic> json, String id) {
    return UserModel(
      uid: id,
      fullName: json['fullName'] ?? json['name'] ?? 'Unknown User',
      email: json['email'] ?? '',
      role: json['role'] ?? 'Organizer',
      profileImageUrl: json['profileImageUrl'] ?? json['photoUrl'],
      profileImageBase64: json['profileImageBase64'] as String?,
      isDarkMode: json['isDarkMode'] ?? false,
      taskReminders: json['taskReminders'] ?? true,
      rsvpAlerts: json['rsvpAlerts'] ?? true,
      pushNotifications: json['pushNotifications'] ?? json['taskReminders'] ?? true,
      emailSummaries: json['emailSummaries'] ?? false,
      busyMode: json['busyMode'] ?? false,
      language: json['language'] ?? 'English',
      defaultEventType: json['defaultEventType'] ?? 'Corporate',
      budgetCurrency: json['budgetCurrency'] ?? 'USD (\$)',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'fullName': fullName,
      'email': email,
      'role': role,
      'profileImageUrl': profileImageUrl,
      'profileImageBase64': profileImageBase64,
      'isDarkMode': isDarkMode,
      'taskReminders': taskReminders,
      'rsvpAlerts': rsvpAlerts,
      'pushNotifications': pushNotifications,
      'emailSummaries': emailSummaries,
      'busyMode': busyMode,
      'language': language,
      'defaultEventType': defaultEventType,
      'budgetCurrency': budgetCurrency,
    };
  }
}
