class GuestModel {
  final String id;
  final String name;
  final String status; // 'pending', 'accepted', 'declined'
  final String category; // e.g., 'Friend', 'Work', 'Family'
  final String? avatarUrl;
  final int additionalGuests;
  final String? dietaryRequirements;

  GuestModel({
    required this.id,
    required this.name,
    required this.status,
    required this.category,
    this.avatarUrl,
    this.additionalGuests = 0,
    this.dietaryRequirements,
  });

  // Calculate initials from name (e.g. "Michael Chen" -> "MC")
  String get initials {
    if (name.isEmpty) return "?";
    List<String> parts = name.trim().split(' ');
    if (parts.length > 1) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name[0].toUpperCase();
  }

  factory GuestModel.fromJson(Map<String, dynamic> json, String id) {
    return GuestModel(
      id: id,
      name: json['name'] ?? '',
      status: json['status'] ?? 'pending',
      category: json['category'] ?? 'Friend',
      avatarUrl: json['avatarUrl'],
      additionalGuests: json['additionalGuests'] ?? 0,
      dietaryRequirements: json['dietaryRequirements'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'status': status,
      'category': category,
      'avatarUrl': avatarUrl,
      'additionalGuests': additionalGuests,
      'dietaryRequirements': dietaryRequirements,
    };
  }
}
