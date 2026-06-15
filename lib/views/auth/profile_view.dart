import 'package:flutter/material.dart';
import '../../ utils/theme_utils.dart';
import '../../ utils/app_translations.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/user_model.dart';
import '../../services/firestore_service.dart';
import '../../widgets/user_profile_avatar.dart';
import 'package:provider/provider.dart';
import '../../view_models/auth_viewmodel.dart';
import '../../services/preferences_service.dart';
import 'login_screen.dart';
import 'edit_profile_view.dart';
import '../settings/settings_view.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirestoreService _firestoreService = FirestoreService();

  UserModel? _userData;
  bool _isLoading = true;
  int _profileImageVersion = 0;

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
    try {
      final User? currentUser = _auth.currentUser;
      if (currentUser != null) {
        UserModel? userDoc = await _firestoreService.getUser(currentUser.uid);
        if (mounted) {
          setState(() {
            _userData =
                userDoc ??
                UserModel(
                  uid: currentUser.uid,
                  fullName: currentUser.displayName ?? 'New User',
                  email: currentUser.email ?? '',
                  role: 'Organizer',
                );
            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _userData = UserModel(
              uid: 'dummy',
              fullName: 'New User',
              email: '',
              role: 'Organizer',
            );
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading profile: $e'.tr(context))),
        );
      }
    }
  }

  Future<void> _signOut() async {
    try {
      await context.read<AuthViewModel>().signOut();
    } catch (_) {
      await _auth.signOut();
      await PreferencesService.instance.clearOnLogout();
    }
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  Future<void> _showPhotoSourceSheet() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Choose photo source'.tr(context),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: context.textColor,
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library, color: Color(0xFF7C3AF5)),
                  title: Text('Gallery'.tr(context)),
                  onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                ),
                ListTile(
                  leading: const Icon(Icons.camera_alt, color: Color(0xFF7C3AF5)),
                  title: Text('Camera'.tr(context)),
                  onTap: () => Navigator.pop(ctx, ImageSource.camera),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (source == null || !mounted) return;
    await _pickAndUploadImage(source);
  }

  Future<void> _pickAndUploadImage(ImageSource source) async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: source,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 85,
    );

    final user = _auth.currentUser;
    if (image == null || user == null) {
      if (image != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Please sign in to upload a photo.'.tr(context)),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    setState(() => _isLoading = true);

    try {
      final result = await _firestoreService.uploadProfileImage(
        user.uid,
        image,
      );

      if (!result.hasImage) {
        throw Exception('Profile photo could not be uploaded. Please try again later.');
      }

      if (result.downloadUrl != null) {
        try {
          await user.updatePhotoURL(result.downloadUrl);
        } catch (_) {
          // Firestore already has the URL for display.
        }
      }

      if (mounted) {
        setState(() => _profileImageVersion++);
      }
      await _fetchUserData();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Profile photo updated'.tr(context)),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        var msg = e.toString().replaceFirst('Exception: ', '');
        if (msg.contains('Firebase Storage is not enabled') ||
            msg.contains('firebase deploy')) {
          msg = 'Profile photo could not be uploaded. Please try again later.'
              .tr(context);
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF7C3AF5)),
        ),
      );
    }

    final String fullName = _userData?.fullName ?? 'New User';
    final String email = _userData?.email ?? '';
    final String role = _userData?.role ?? 'Organizer';

    return Scaffold(
      backgroundColor: context.bgColor,
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Top Gradient Section
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.only(top: 60, bottom: 80),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF6D28D9), // Deep purple
                        Color(0xFF9333EA), // Purple
                        Color(0xFFEC4899), // Pink
                      ],
                    ),
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(40),
                      bottomRight: Radius.circular(40),
                    ),
                  ),
                  child: Column(
                    children: [
                      // AppBar items
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24.0),
                        child: Row(
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                color: context.cardColor.withOpacity(0.2),
                                shape: BoxShape.circle,
                              ),
                              child: IconButton(
                                icon: Icon(
                                  Icons.arrow_back,
                                  color: context.cardColor,
                                ),
                                onPressed: () => Navigator.pop(context),
                              ),
                            ),
                            Expanded(
                              child: Center(
                                child: Text(
                                  'Profile'.tr(context),
                                  style: TextStyle(
                                    color: context.cardColor,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            Container(
                              decoration: BoxDecoration(
                                color: context.cardColor.withOpacity(0.2),
                                shape: BoxShape.circle,
                              ),
                              child: IconButton(
                                icon: Icon(
                                  Icons.settings_outlined,
                                  color: context.cardColor,
                                ),
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const SettingsScreen(),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 30),

                      // Avatar
                      GestureDetector(
                        onTap: _showPhotoSourceSheet,
                        child: Stack(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: context.cardColor,
                                shape: BoxShape.circle,
                              ),
                              child: UserProfileAvatar(
                                key: ValueKey(
                                  '${_userData?.profileImageUrl}_'
                                  '${_userData?.profileImageBase64?.length}_'
                                  '$_profileImageVersion',
                                ),
                                user: _userData,
                                initials: _getInitials(fullName),
                                radius: 50,
                                cacheVersion: _profileImageVersion,
                                initialsStyle: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 32,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: context.cardColor,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.camera_alt,
                                  color: Color(0xFF7C3AF5),
                                  size: 16,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Name
                      Text(
                        fullName,
                        style: TextStyle(
                          color: context.cardColor,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Role Badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: context.cardColor.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: Color(0xFF10B981), // Green dot
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              role.toUpperCase(),
                              style: TextStyle(
                                color: context.cardColor,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // White Card
                Positioned(
                  top: 360, // Adjust based on gradient height
                  left: 24,
                  right: 24,
                  child: Container(
                    decoration: BoxDecoration(
                      color: context.cardColor,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Color(0xFF7C3AF5).withOpacity(
                            context.isDarkMode ? 0.2 : 0.05,
                          ),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      children: [
                        _buildProfileItem(
                          icon: Icons.person,
                          iconBgColor: const Color(0xFFF3E8FF),
                          iconColor: const Color(0xFF7C3AF5),
                          label: 'FULL NAME',
                          value: fullName,
                        ),
                        const Divider(
                          height: 1,
                          color: Color(0xFFF1F5F9),
                          indent: 80,
                          endIndent: 24,
                        ),
                        _buildProfileItem(
                          icon: Icons.email,
                          iconBgColor: const Color(0xFFFAF5FF),
                          iconColor: const Color(0xFFA855F7),
                          label: 'EMAIL ADDRESS',
                          value: email,
                        ),
                        const Divider(
                          height: 1,
                          color: Color(0xFFF1F5F9),
                          indent: 80,
                          endIndent: 24,
                        ),
                        _buildProfileItem(
                          icon: Icons.badge,
                          iconBgColor: const Color(0xFFFFF1F2),
                          iconColor: const Color(0xFFE11D48),
                          label: 'CURRENT ROLE',
                          value: role,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 320), // Spacing for the overlapping card
            // Buttons
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        if (_userData != null) {
                          final result = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  EditProfileScreen(user: _userData!),
                            ),
                          );
                          if (result == true) {
                            setState(() {
                              _isLoading = true;
                            });
                            _fetchUserData(); // Refresh data
                          }
                        }
                      },
                      icon: const Icon(Icons.edit, color: Color(0xFF7C3AED)),
                      label: Text(
                        'Edit Profile'.tr(context),
                        style: TextStyle(
                          color: Color(0xFF475569),
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(
                          color: Color(0xFFE2E8F0),
                          width: 2,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        backgroundColor: context.cardColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton.icon(
                      onPressed: _signOut,
                      icon: Icon(Icons.logout, color: context.cardColor),
                      label: Text(
                        'Sign Out'.tr(context),
                        style: TextStyle(
                          color: context.cardColor,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AF5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileItem({
    required IconData icon,
    required Color iconBgColor,
    required Color iconColor,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: iconBgColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.tr(context),
                  style: const TextStyle(
                    color: Color(0xFFA78BFA),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    color: Color(0xFF3B0764),
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
