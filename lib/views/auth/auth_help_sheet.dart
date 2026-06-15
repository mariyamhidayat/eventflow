import 'package:flutter/material.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:url_launcher/url_launcher.dart';
import 'login_screen.dart';

Future<void> showAuthHelpSheet(
  BuildContext context, {
  bool isSignup = false,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Need Help?'.tr(context),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF3B0764),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isSignup
                    ? 'Tips for creating your EventFlow account.'.tr(context)
                    : 'Tips for signing in to EventFlow.'.tr(context),
                style: const TextStyle(
                  fontSize: 14,
                  color: Color(0xFF7C3AED),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              _HelpTile(
                icon: Icons.lock_outline,
                title: 'Password requirements'.tr(context),
                subtitle:
                    'Use at least 8 characters with letters and numbers.'.tr(
                      context,
                    ),
              ),
              if (isSignup)
                _HelpTile(
                  icon: Icons.person_outline,
                  title: 'Choose your role'.tr(context),
                  subtitle:
                      'Organizer plans events. Staff helps on event day.'.tr(
                        context,
                      ),
                ),
              _HelpTile(
                icon: Icons.login,
                title: isSignup
                    ? 'Already registered?'.tr(context)
                    : 'Back to login'.tr(context),
                subtitle: 'Open the login screen.'.tr(context),
                onTap: () {
                  Navigator.pop(sheetContext);
                  if (isSignup) {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const LoginScreen(),
                      ),
                    );
                  } else {
                    Navigator.pop(context);
                  }
                },
              ),
              _HelpTile(
                icon: Icons.mail_outline,
                title: 'Contact support'.tr(context),
                subtitle: 'support@eventflow.app'.tr(context),
                onTap: () async {
                  final uri = Uri.parse(
                    'mailto:support@eventflow.app?subject=EventFlow%20Help',
                  );
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri);
                  }
                },
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7C3AF5),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Got it'.tr(context),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _HelpTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _HelpTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF2FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: const Color(0xFF7C3AF5), size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: Color(0xFF3B0764),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF7C3AED),
                        ),
                      ),
                    ],
                  ),
                ),
                if (onTap != null)
                  const Icon(
                    Icons.chevron_right,
                    color: Color(0xFFA78BFA),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
