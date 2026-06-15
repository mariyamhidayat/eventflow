import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:eventflow/views/auth/login_screen.dart';
import 'package:eventflow/navigation/main_navigation.dart';
import 'package:eventflow/navigation/nav_controller.dart';
import 'package:eventflow/MV/settings_controller.dart';
import 'package:eventflow/services/firestore_service.dart';
import 'package:eventflow/services/preferences_service.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _resolveStartupRoute();
  }

  /// Shows branding briefly, then routes based on Firebase + local session.
  Future<void> _resolveStartupRoute() async {
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;

    final prefs = PreferencesService.instance;
    final user = FirebaseAuth.instance.currentUser;

    if (user != null) {
      final cached = prefs.getUserProfile();
      await prefs.persistAuthSession(
        userId: user.uid,
        email: user.email ?? cached?.email ?? '',
        fullName: user.displayName ?? cached?.fullName ?? 'User',
        role: cached?.role ?? 'Organizer',
        profileImageUrl: user.photoURL ?? cached?.profileImageUrl,
      );

      if (!mounted) return;
      context.read<NavController>().resetToHome();
      FirestoreService().ensureUserDocument(user);
      context.read<SettingsController>().initFromFirestore();

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const MainNavigation()),
      );
      return;
    }

    if (prefs.isLoggedIn) {
      await prefs.clearOnLogout();
    }

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFE26CAE),
              Color(0xFFBA4AA1),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                RichText(
                  text: TextSpan(
                    style: TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1.0,
                      shadows: [
                        Shadow(
                          color: Color(0xFF7C3AF5).withValues(alpha: 0.15),
                          offset: const Offset(0, 4),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    children: const [
                      TextSpan(
                        text: 'Event',
                        style: TextStyle(color: Colors.white),
                      ),
                      TextSpan(
                        text: 'Flow',
                        style: TextStyle(
                          color: Color(0xFFF0E596),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  width: 50,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
