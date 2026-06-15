/// Lightweight user profile snapshot cached locally for fast startup.
class CachedUserProfile {
  final String userId;
  final String email;
  final String fullName;
  final String role;
  final String? profileImageUrl;

  const CachedUserProfile({
    required this.userId,
    required this.email,
    required this.fullName,
    required this.role,
    this.profileImageUrl,
  });

  bool get isEmpty => userId.isEmpty;
}
