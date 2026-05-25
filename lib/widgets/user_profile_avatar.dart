import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/user_model.dart';

class UserProfileAvatar extends StatelessWidget {
  final UserModel? user;
  final double radius;
  final String initials;
  final int? cacheVersion;
  final Color? backgroundColor;
  final TextStyle? initialsStyle;

  const UserProfileAvatar({
    super.key,
    required this.user,
    required this.initials,
    this.radius = 50,
    this.cacheVersion,
    this.backgroundColor,
    this.initialsStyle,
  });

  ImageProvider? _imageProvider() {
    final b64 = user?.profileImageBase64;
    if (b64 != null && b64.isNotEmpty) {
      try {
        return MemoryImage(base64Decode(b64));
      } catch (_) {
        return null;
      }
    }
    final url = user?.profileImageUrl;
    if (url == null || url.isEmpty) return null;
    final v = cacheVersion ?? 0;
    final uri = url.contains('?') ? '$url&v=$v' : '$url?v=$v';
    return NetworkImage(uri);
  }

  @override
  Widget build(BuildContext context) {
    final image = _imageProvider();
    return CircleAvatar(
      radius: radius,
      backgroundImage: image,
      backgroundColor: backgroundColor ?? const Color(0xFF7C3AF5),
      child: image == null
          ? Text(
              initials,
              style: initialsStyle ??
                  TextStyle(
                    color: Colors.white,
                    fontSize: radius * 0.64,
                    fontWeight: FontWeight.bold,
                  ),
            )
          : null,
    );
  }
}
