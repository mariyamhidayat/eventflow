import 'package:cloud_functions/cloud_functions.dart';

class PasswordResetService {
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  Future<void> requestOtp(String email) async {
    final callable = _functions.httpsCallable('requestPasswordResetOtp');
    await callable.call(<String, dynamic>{
      'email': email.trim().toLowerCase(),
    });
  }

  Future<void> verifyOtp({
    required String email,
    required String otp,
  }) async {
    final callable = _functions.httpsCallable('verifyPasswordResetOtp');
    await callable.call(<String, dynamic>{
      'email': email.trim().toLowerCase(),
      'otp': otp.trim(),
    });
  }

  Future<void> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    final callable = _functions.httpsCallable('resetPasswordWithOtp');
    await callable.call(<String, dynamic>{
      'email': email.trim().toLowerCase(),
      'otp': otp.trim(),
      'newPassword': newPassword,
    });
  }

  String errorMessage(Object error) {
    if (error is FirebaseFunctionsException) {
      switch (error.code) {
        case 'invalid-argument':
          return error.message ?? 'Please check your details and try again.';
        case 'not-found':
          return error.message ?? 'No account found for this email.';
        case 'permission-denied':
          return error.message ?? 'Invalid verification code.';
        case 'deadline-exceeded':
          return error.message ??
              'Verification code expired. Request a new code.';
        case 'resource-exhausted':
          return error.message ?? 'Too many attempts. Request a new code.';
        case 'unavailable':
          return 'Service unavailable. Please try again later.';
        default:
          return error.message ?? 'Something went wrong. Please try again.';
      }
    }
    final text = error.toString();
    if (text.contains('Exception: ')) {
      return text.replaceFirst('Exception: ', '');
    }
    return 'Something went wrong. Please try again.';
  }
}
