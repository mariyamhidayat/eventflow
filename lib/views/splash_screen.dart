import 'package:flutter/material.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:eventflow/ utils/refactor.dart';
import 'package:eventflow/ utils/refactor_deep.dart';
import 'package:eventflow/ utils/fix_const.dart';
import 'package:eventflow/ utils/restore_lines.dart';
import 'package:eventflow/views/auth/login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _navigateToLogin();
  }

  Future<void> _navigateToLogin() async {
    // 2-3 seconds delay as requested
    await Future.delayed(const Duration(seconds: 3));
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
      );
    }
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
              Color(0xFFE26CAE), // Top pink color
              Color(0xFFBA4AA1), // Bottom purple color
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
                      fontSize: 48, // Large font size to match the image
                      fontWeight: FontWeight.w900, // Very bold font
                      letterSpacing:
                          -1.0, // Slight negative letter spacing for tight look
                      shadows: [
                        Shadow(
                          color: Colors.black.withOpacity(0.15),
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
                        ), // Pale yellow/cream color
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12), // Spacing between text and line
                Container(
                  width: 50,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.8),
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
