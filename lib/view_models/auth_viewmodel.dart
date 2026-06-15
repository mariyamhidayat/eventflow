import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../services/firestore_service.dart';
import '../services/preferences_service.dart';

enum UserRole { organizer, staff }

class AuthViewModel extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirestoreService _firestoreService = FirestoreService();
  final PreferencesService _preferences = PreferencesService.instance;

  final GoogleSignIn _googleSignIn = GoogleSignIn();

  String _name = '';
  String _email = '';
  String _password = '';
  bool _isLoading = false;
  bool _isPasswordVisible = false;
  UserRole _selectedRole = UserRole.organizer;

  String get name => _name;
  String get email => _email;
  String get password => _password;
  bool get isLoading => _isLoading;
  bool get isPasswordVisible => _isPasswordVisible;
  UserRole get selectedRole => _selectedRole;

  void setName(String value) {
    _name = value;
    notifyListeners();
  }

  void setEmail(String value) {
    _email = value;
    notifyListeners();
  }

  void setPassword(String value) {
    _password = value;
    notifyListeners();
  }

  void setRole(UserRole role) {
    _selectedRole = role;
    notifyListeners();
  }

  void togglePasswordVisibility() {
    _isPasswordVisible = !_isPasswordVisible;
    notifyListeners();
  }

  String get _roleLabel =>
      _selectedRole == UserRole.organizer ? 'Organizer' : 'Staff';

  Future<void> _persistAuthSession({
    String? fullName,
    String? role,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      await _preferences.persistAuthSession(
        userId: user.uid,
        email: user.email ?? '',
        fullName: fullName ?? user.displayName ?? 'User',
        role: role ?? 'Organizer',
        profileImageUrl: user.photoURL,
      );
    } catch (e, stack) {
      debugPrint('persistAuthSession failed: $e\n$stack');
    }
  }

  /// Signs out from Firebase/Google and clears local session preferences.
  Future<void> signOut() async {
    try {
      if (!kIsWeb) {
        await _googleSignIn.signOut();
      }
      await _auth.signOut();
      await _preferences.clearOnLogout();
    } catch (e, stack) {
      debugPrint('signOut failed: $e\n$stack');
      rethrow;
    }
  }

  Future<void> _ensureFirestoreUserSafely({
    String? fullName,
    String? role,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return;
    try {
      await _firestoreService.ensureUserDocument(
        user,
        fullName: fullName,
        role: role,
      );
    } catch (e, stack) {
      debugPrint('ensureUserDocument failed: $e\n$stack');
    }
  }

  String _errorMessage(Object error) {
    if (error is FirebaseAuthException) {
      return _getAuthErrorMessage(error.code);
    }
    if (error is FirebaseException) {
      return error.message ?? 'Could not save profile data. Try again.';
    }
    final text = error.toString();
    if (text.contains('Exception: ')) {
      return text.replaceFirst('Exception: ', '');
    }
    return 'Something went wrong. Please try again.';
  }

  Future<void> login(
    VoidCallback onSuccess,
    void Function(String) onError,
  ) async {
    if (_email.trim().isEmpty || _password.isEmpty) {
      onError('Please enter both email and password.');
      return;
    }

    _isLoading = true;
    notifyListeners();

    try {
      await _auth.signInWithEmailAndPassword(
        email: _email.trim(),
        password: _password,
      );
      await _persistAuthSession();
      _isLoading = false;
      notifyListeners();
      onSuccess();
      _ensureFirestoreUserSafely();
    } on FirebaseAuthException catch (e) {
      _isLoading = false;
      notifyListeners();
      onError(_getAuthErrorMessage(e.code));
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      onError(_errorMessage(e));
    }
  }

  Future<void> signInWithGoogle(
    VoidCallback onSuccess,
    void Function(String) onError,
  ) async {
    _isLoading = true;
    notifyListeners();

    try {
      if (kIsWeb) {
        final authProvider = GoogleAuthProvider();
        await _auth.signInWithPopup(authProvider);
        await _persistAuthSession(
          fullName: _auth.currentUser?.displayName,
          role: 'Organizer',
        );
        _isLoading = false;
        notifyListeners();
        onSuccess();
        _ensureFirestoreUserSafely(
          fullName: _auth.currentUser?.displayName,
          role: 'Organizer',
        );
        return;
      }

      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

      if (googleUser == null) {
        _isLoading = false;
        notifyListeners();
        return;
      }

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      if (googleAuth.accessToken == null && googleAuth.idToken == null) {
        _isLoading = false;
        notifyListeners();
        onError('Authentication failed: Missing Google tokens.');
        return;
      }

      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      await _auth.signInWithCredential(credential);
      await _persistAuthSession(
        fullName: googleUser.displayName,
        role: 'Organizer',
      );
      _isLoading = false;
      notifyListeners();
      onSuccess();
      _ensureFirestoreUserSafely(
        fullName: googleUser.displayName,
        role: 'Organizer',
      );
    } on FirebaseAuthException catch (e) {
      _isLoading = false;
      notifyListeners();
      onError(_getAuthErrorMessage(e.code));
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      onError(_errorMessage(e));
    }
  }

  Future<void> sendPasswordResetEmail(
    String email,
    VoidCallback onSuccess,
    void Function(String) onError,
  ) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty) {
      onError('Please enter your email address.');
      return;
    }

    _isLoading = true;
    notifyListeners();

    try {
      await _auth.sendPasswordResetEmail(email: trimmed);
      _isLoading = false;
      notifyListeners();
      onSuccess();
    } on FirebaseAuthException catch (e) {
      _isLoading = false;
      notifyListeners();
      onError(_getAuthErrorMessage(e.code));
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      onError(_errorMessage(e));
    }
  }

  Future<void> signUp(
    VoidCallback onSuccess,
    void Function(String) onError,
  ) async {
    if (_email.trim().isEmpty || _password.isEmpty || _name.trim().isEmpty) {
      onError('Please fill in all fields.');
      return;
    }

    if (_password.length < 8) {
      onError('Password must be at least 8 characters long.');
      return;
    }

    _isLoading = true;
    notifyListeners();

    try {
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: _email.trim(),
        password: _password,
      );

      final user = userCredential.user;
      if (user == null) {
        throw FirebaseAuthException(
          code: 'internal-error',
          message: 'Account was created but sign-in failed. Please log in.',
        );
      }

      try {
        await user.updateDisplayName(_name.trim());
      } catch (e) {
        debugPrint('updateDisplayName failed: $e');
      }

      await _persistAuthSession(
        fullName: _name.trim(),
        role: _roleLabel,
      );
      _isLoading = false;
      notifyListeners();
      onSuccess();
      _ensureFirestoreUserSafely(
        fullName: _name.trim(),
        role: _roleLabel,
      );
    } on FirebaseAuthException catch (e) {
      _isLoading = false;
      notifyListeners();
      onError(_getAuthErrorMessage(e.code));
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      onError(_errorMessage(e));
    }
  }

  String _getAuthErrorMessage(String errorCode) {
    switch (errorCode) {
      case 'user-not-found':
      case 'invalid-credential':
        return 'Invalid email or password.';
      case 'wrong-password':
        return 'Wrong password provided.';
      case 'email-already-in-use':
        return 'An account already exists for that email.';
      case 'invalid-email':
        return 'The email address is not valid.';
      case 'weak-password':
        return 'The password provided is too weak.';
      case 'user-disabled':
        return 'This user account has been disabled.';
      case 'missing-email':
        return 'Please enter your email address.';
      case 'account-exists-with-different-credential':
        return 'Account exists with different credentials.';
      case 'network-request-failed':
        return 'Network error. Check your internet connection.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait and try again.';
      case 'internal-error':
        return 'Server error. Please try again in a moment.';
      default:
        return 'Authentication failed. Please try again.';
    }
  }
}
