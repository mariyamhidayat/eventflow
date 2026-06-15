import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:eventflow/ utils/app_translations.dart';
import '../../services/password_reset_service.dart';
import 'auth_flow_scaffold.dart';
import 'forgot_password_new_password_view.dart';

class ForgotPasswordOtpView extends StatefulWidget {
  final String email;

  const ForgotPasswordOtpView({super.key, required this.email});

  @override
  State<ForgotPasswordOtpView> createState() => _ForgotPasswordOtpViewState();
}

class _ForgotPasswordOtpViewState extends State<ForgotPasswordOtpView> {
  final _otpController = TextEditingController();
  final PasswordResetService _passwordResetService = PasswordResetService();
  bool _isVerifying = false;
  bool _isResending = false;

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _verifyAndContinue() async {
    if (_isVerifying || _isResending) return;

    final otp = _otpController.text.trim();
    if (otp.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Enter the 6-digit verification code.'.tr(context)),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isVerifying = true);

    try {
      await _passwordResetService.verifyOtp(
        email: widget.email,
        otp: otp,
      );
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ForgotPasswordNewPasswordView(
            email: widget.email,
            otp: otp,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_passwordResetService.errorMessage(error)),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  Future<void> _resendOtp() async {
    if (_isResending || _isVerifying) return;
    setState(() => _isResending = true);
    try {
      await _passwordResetService.requestOtp(widget.email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Verification code sent.'.tr(context)),
          backgroundColor: Colors.green,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_passwordResetService.errorMessage(error)),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  void _continueToNewPassword() {
    _verifyAndContinue();
  }

  @override
  Widget build(BuildContext context) {
    return AuthFlowScaffold(
      title: 'Verify Code',
      subtitle: 'Enter the 6-digit code sent to your email.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.email,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF3B0764),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _otpController,
            enabled: !_isVerifying && !_isResending,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'Verification Code'.tr(context),
              hintText: '000000',
              counterText: '',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: (_isVerifying || _isResending) ? null : _continueToNewPassword,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7C3AF5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: _isVerifying
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                'Verify Code'.tr(context),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ),
          TextButton(
            onPressed: (_isVerifying || _isResending) ? null : _resendOtp,
            child: _isResending
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text('Resend Code'.tr(context)),
          ),
        ],
      ),
    );
  }
}
