import 'package:flutter/material.dart';
import '../../ utils/theme_utils.dart';
import '../../ utils/app_translations.dart';
import '../../view_models/auth_viewmodel.dart';
import 'login_screen.dart';
import 'auth_help_sheet.dart';
import '../../navigation/main_navigation.dart';
import '../../navigation/nav_controller.dart';
import 'package:provider/provider.dart';
import '../../MV/settings_controller.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final AuthViewModel _viewModel = AuthViewModel();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _nameController.addListener(() => _viewModel.setName(_nameController.text));
    _emailController.addListener(
      () => _viewModel.setEmail(_emailController.text),
    );
    _passwordController.addListener(
      () => _viewModel.setPassword(_passwordController.text),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  void _navigateToDashboard() {
    final settings = context.read<SettingsController>();
    context.read<NavController>().resetToHome();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const MainNavigation()),
    );
    settings.initFromFirestore();
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  void _handleSignup() {
    _viewModel.signUp(_navigateToDashboard, _showError);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, child) {
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 16.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // App Bar area
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: context.cardColor.withOpacity(0.1),
                          ),
                        ),
                        child: IconButton(
                          icon: Icon(
                            Icons.arrow_back,
                            color: context.cardColor,
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            showAuthHelpSheet(context, isSignup: true),
                        child: Text(
                          'Need Help?'.tr(context),
                          style: TextStyle(
                            color: context.cardColor.withOpacity(0.7),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),

                  // Title
                  Text(
                    "Let's get".tr(context),
                    style: TextStyle(
                      color: context.cardColor,
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                      height: 1.1,
                    ),
                  ),
                  ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [Color(0xFF6F7AF7), Color(0xFFD64E9B)],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ).createShader(bounds),
                    child: Text(
                      'started!'.tr(context),
                      style: TextStyle(
                        color: context.cardColor,
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                        height: 1.1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Subtitle
                  Text(
                    'Create an account to unlock full access to\nevents and management tools.'
                        .tr(context),
                    style: TextStyle(
                      color: const Color(0xFF8B92A5),
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Form Fields
                  _buildTextField(
                    label: 'Full Name',
                    hint: 'e.g. Alex Johnson',
                    icon: Icons.person,
                    controller: _nameController,
                  ),
                  const SizedBox(height: 20),

                  _buildTextField(
                    label: 'Email Address',
                    hint: 'name@example.com',
                    icon: Icons.email_outlined,
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 20),

                  _buildTextField(
                    label: 'Password',
                    hint: 'Min. 8 characters',
                    icon: Icons.lock_outline,
                    controller: _passwordController,
                    obscureText: !_viewModel.isPasswordVisible,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _viewModel.isPasswordVisible
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        color: context.subtitleColor,
                      ),
                      onPressed: _viewModel.togglePasswordVisibility,
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Role Selection
                  Text(
                    'I am joining as:'.tr(context),
                    style: TextStyle(
                      color: Color(0xFF8B92A5),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _RoleCard(
                          title: 'Organizer',
                          icon: Icons.event_note,
                          iconColor: const Color(0xFF5A66E8),
                          iconBgColor: const Color(0xFF282C50),
                          isSelected:
                              _viewModel.selectedRole == UserRole.organizer,
                          onTap: () => _viewModel.setRole(UserRole.organizer),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _RoleCard(
                          title: 'Staff Member',
                          icon: Icons.badge_outlined,
                          iconColor: const Color(0xFFE5214F),
                          iconBgColor: const Color(0xFF3D2030),
                          isSelected: _viewModel.selectedRole == UserRole.staff,
                          onTap: () => _viewModel.setRole(UserRole.staff),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),

                  // Create Account Button
                  Container(
                    width: double.infinity,
                    height: 56,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      gradient: const LinearGradient(
                        colors: [Color(0xFFF33A5E), Color(0xFFE5214F)],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFE5214F).withOpacity(0.3),
                          blurRadius: 15,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: ElevatedButton(
                      onPressed: _viewModel.isLoading ? null : _handleSignup,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                      child: _viewModel.isLoading
                          ? SizedBox(
                              height: 24,
                              width: 24,
                              child: CircularProgressIndicator(
                                color: context.cardColor,
                                strokeWidth: 2,
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Create Account'.tr(context),
                                  style: TextStyle(
                                    color: context.cardColor,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                SizedBox(width: 8),
                                Icon(
                                  Icons.arrow_forward,
                                  color: context.cardColor,
                                  size: 20,
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Login Link
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Already have an account? '.tr(context),
                        style: TextStyle(color: Color(0xFF8B92A5)),
                      ),
                      GestureDetector(
                        onTap: () {
                          // Navigate to login screen if not already there,
                          // but since we usually pop back, let's pop.
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const LoginScreen(),
                            ),
                          );
                        },
                        child: Text(
                          'Log in'.tr(context),
                          style: TextStyle(
                            color: Color(0xFF5A66E8),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required String hint,
    required IconData icon,
    required TextEditingController controller,
    bool obscureText = false,
    TextInputType keyboardType = TextInputType.text,
    Widget? suffixIcon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.tr(context),
          style: const TextStyle(
            color: Color(0xFF8B92A5),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          style: TextStyle(color: context.cardColor),
          decoration: InputDecoration(
            hintText: hint.tr(context),
            hintStyle: const TextStyle(color: Color(0xFF4B5162)),
            prefixIcon: Icon(icon, color: const Color(0xFF8B92A5)),
            suffixIcon: suffixIcon,
            filled: true,
            fillColor: const Color(0xFF1E2235),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(vertical: 18),
          ),
        ),
      ],
    );
  }
}

class _RoleCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color iconColor;
  final Color iconBgColor;
  final bool isSelected;
  final VoidCallback onTap;

  const _RoleCard({
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.iconBgColor,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 110,
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF1C2039) : const Color(0xFF1E2235),
          borderRadius: BorderRadius.circular(16),
          border: isSelected
              ? Border.all(color: const Color(0xFF5A66E8), width: 1.5)
              : null,
        ),
        child: Stack(
          children: [
            if (isSelected)
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFF5A66E8),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.check, color: context.cardColor, size: 14),
                ),
              ),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: iconBgColor,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: iconColor, size: 24),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title.tr(context),
                    style: TextStyle(
                      color: context.cardColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
