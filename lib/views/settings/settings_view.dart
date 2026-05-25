import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../MV/settings_controller.dart';
import '../../services/firestore_service.dart';
import '../../models/user_model.dart';
import '../../widgets/user_profile_avatar.dart';
import '../auth/edit_profile_view.dart';
import '../auth/change_password_view.dart';
import 'package:eventflow/ utils/app_translations.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirestoreService _firestoreService = FirestoreService();
  UserModel? _user;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchUserData();
  }

  String _getInitials(String name) {
    if (name.trim().isEmpty) return 'U';
    List<String> parts = name.trim().split(' ');
    if (parts.length > 1) {
      return '${parts[0][0]}${parts[parts.length - 1][0]}'.toUpperCase();
    }
    return parts[0][0].toUpperCase();
  }

  Future<void> _fetchUserData() async {
    final User? currentUser = _auth.currentUser;
    if (currentUser != null) {
      UserModel? userModel = await _firestoreService.getUser(currentUser.uid);
      if (userModel == null) {
        userModel = UserModel(
          uid: currentUser.uid,
          fullName: currentUser.displayName ?? 'New User',
          email: currentUser.email ?? '',
          role: 'Organizer',
        );
      }
      if (mounted) {
        setState(() {
          _user = userModel;
          _isLoading = false;
        });
      }
    } else {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsController = Provider.of<SettingsController>(context);

    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: Color(0xFF7C3AF5))),
      );
    }

    final isDark = settingsController.isDarkMode;
    final bgColor = isDark ? const Color(0xFF121212) : const Color(0xFFF8FAFC);
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: textColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'settings'.tr(context),
          style: TextStyle(
            color: textColor,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Profile Section
              if (_user != null) _buildProfileCard(context, cardColor, textColor, isDark),
              if (_user != null) const SizedBox(height: 32),

              _buildSectionHeader('preferences'.tr(context)),
              _buildSwitchTile(
                icon: Icons.dark_mode_outlined,
                iconColor: const Color(0xFF3B82F6),
                iconBgColor: isDark ? const Color(0xFF3B82F6).withOpacity(0.2) : const Color(0xFFEFF6FF),
                title: 'dark_mode'.tr(context),
                value: settingsController.isDarkMode,
                onChanged: (value) => settingsController.toggleDarkMode(value),
                cardColor: cardColor,
                textColor: textColor,
              ),
              _buildSwitchTile(
                icon: Icons.notifications_active_outlined,
                iconColor: const Color(0xFFF59E0B),
                iconBgColor: isDark ? const Color(0xFFF59E0B).withOpacity(0.2) : const Color(0xFFFFFBEB),
                title: 'task_reminders'.tr(context),
                value: settingsController.taskReminders,
                onChanged: (value) => settingsController.toggleTaskReminders(value),
                cardColor: cardColor,
                textColor: textColor,
              ),
              _buildSwitchTile(
                icon: Icons.mark_email_unread_outlined,
                iconColor: const Color(0xFF10B981),
                iconBgColor: isDark ? const Color(0xFF10B981).withOpacity(0.2) : const Color(0xFFECFDF5),
                title: 'rsvp_alerts'.tr(context),
                value: settingsController.rsvpAlerts,
                onChanged: (value) => settingsController.toggleRsvpAlerts(value),
                cardColor: cardColor,
                textColor: textColor,
              ),

              const SizedBox(height: 32),
              _buildSectionHeader('regional'.tr(context)),
              
              _buildDropdownTile(
                icon: Icons.language_outlined,
                iconColor: const Color(0xFFA855F7),
                iconBgColor: isDark ? const Color(0xFFA855F7).withOpacity(0.2) : const Color(0xFFFAF5FF),
                title: 'language'.tr(context),
                value: settingsController.language,
                items: ['English', 'Urdu'],
                onChanged: (value) => settingsController.setLanguage(value!),
                cardColor: cardColor,
                textColor: textColor,
              ),
              _buildDropdownTile(
                icon: Icons.attach_money_outlined,
                iconColor: const Color(0xFFE11D48),
                iconBgColor: isDark ? const Color(0xFFE11D48).withOpacity(0.2) : const Color(0xFFFFF1F2),
                title: 'currency'.tr(context),
                value: settingsController.budgetCurrency,
                items: ['USD (\$)', 'EUR (€)', 'GBP (£)', 'PKR (₨)'],
                onChanged: (value) => settingsController.setBudgetCurrency(value!),
                cardColor: cardColor,
                textColor: textColor,
              ),
              _buildDropdownTile(
                icon: Icons.event_note_outlined,
                iconColor: const Color(0xFF0EA5E9),
                iconBgColor: isDark ? const Color(0xFF0EA5E9).withOpacity(0.2) : const Color(0xFFF0F9FF),
                title: 'default_event_type'.tr(context),
                value: settingsController.defaultEventType,
                items: ['Corporate', 'Wedding', 'Birthday', 'Social'],
                onChanged: (value) => settingsController.setDefaultEventType(value!),
                cardColor: cardColor,
                textColor: textColor,
              ),

              const SizedBox(height: 32),
              _buildSectionHeader('security'.tr(context)),
              _buildActionTile(
                icon: Icons.lock_outline,
                iconColor: const Color(0xFF64748B),
                iconBgColor: isDark ? const Color(0xFF64748B).withOpacity(0.2) : const Color(0xFFF1F5F9),
                title: 'change_password'.tr(context),
                cardColor: cardColor,
                textColor: textColor,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const ChangePasswordScreen()),
                  );
                },
              ),
              
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileCard(BuildContext context, Color cardColor, Color textColor, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          UserProfileAvatar(
            user: _user,
            initials: _getInitials(_user?.fullName ?? ''),
            radius: 30,
            initialsStyle: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _user?.fullName ?? 'New User',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _user?.email ?? '',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined, color: Color(0xFF7C3AF5)),
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => EditProfileScreen(user: _user!),
                ),
              );
              if (result == true) {
                setState(() => _isLoading = true);
                _fetchUserData();
              }
            },
          )
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0, left: 4.0),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          color: Color(0xFF94A3B8),
          fontSize: 12,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
    required Color cardColor,
    required Color textColor,
  }) {
    return _buildBaseTile(
      icon: icon,
      iconColor: iconColor,
      iconBgColor: iconBgColor,
      title: title,
      cardColor: cardColor,
      textColor: textColor,
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeColor: const Color(0xFF7C3AF5),
        activeTrackColor: const Color(0xFF7C3AF5).withOpacity(0.2),
      ),
    );
  }

  Widget _buildDropdownTile({
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required String title,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    required Color cardColor,
    required Color textColor,
  }) {
    return _buildBaseTile(
      icon: icon,
      iconColor: iconColor,
      iconBgColor: iconBgColor,
      title: title,
      cardColor: cardColor,
      textColor: textColor,
      trailing: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: items.contains(value) ? value : items.first,
          icon: const Icon(Icons.keyboard_arrow_down, color: Color(0xFF94A3B8)),
          style: TextStyle(
            color: textColor,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          dropdownColor: cardColor,
          onChanged: onChanged,
          items: items.map<DropdownMenuItem<String>>((String item) {
            return DropdownMenuItem<String>(
              value: item,
              child: Text(item),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required String title,
    required Color cardColor,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: _buildBaseTile(
        icon: icon,
        iconColor: iconColor,
        iconBgColor: iconBgColor,
        title: title,
        cardColor: cardColor,
        textColor: textColor,
        trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Color(0xFF94A3B8)),
      ),
    );
  }

  Widget _buildBaseTile({
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required String title,
    required Color cardColor,
    required Color textColor,
    required Widget trailing,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconBgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: textColor,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}
