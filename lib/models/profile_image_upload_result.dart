class ProfileImageUploadResult {
  final String? downloadUrl;
  final String? base64Data;
  final bool savedToFirestoreOnly;

  const ProfileImageUploadResult({
    this.downloadUrl,
    this.base64Data,
    this.savedToFirestoreOnly = false,
  });

  bool get hasImage =>
      (downloadUrl != null && downloadUrl!.isNotEmpty) ||
      (base64Data != null && base64Data!.isNotEmpty);
}
