class VenueItemModel {
  final String id;
  final String title;
  final String location;
  final String status; // pending, confirmed
  final String notes;
  final String category;
  final String? imageUrl;
  final double rating;
  final int reviewCount;
  final String openStatus;
  final String phone;
  final String website;
  final String whatsapp;
  final int capacity;
  final String capacityTier;
  final double price;
  final double? latitude;
  final double? longitude;
  final bool isFavorite;

  VenueItemModel({
    required this.id,
    required this.title,
    required this.location,
    required this.status,
    this.notes = '',
    this.category = 'VENUE',
    this.imageUrl,
    this.rating = 0,
    this.reviewCount = 0,
    this.openStatus = 'Open now',
    this.phone = '',
    this.website = '',
    this.whatsapp = '',
    this.capacity = 0,
    this.capacityTier = '',
    this.price = 0,
    this.latitude,
    this.longitude,
    this.isFavorite = false,
  });

  bool get isPending => status.toLowerCase() == 'pending';
  bool get isConfirmed => status.toLowerCase() == 'confirmed';

  String get displayCapacityTier {
    if (capacityTier.isNotEmpty) return capacityTier.toUpperCase();
    if (capacity >= 300) return 'LARGE';
    if (capacity >= 100) return 'MEDIUM';
    return 'SMALL';
  }

  String get chatNumber => whatsapp.isNotEmpty ? whatsapp : phone;

  factory VenueItemModel.fromJson(Map<String, dynamic> json, String id) {
    return VenueItemModel(
      id: id,
      title: json['title'] ?? '',
      location: json['location'] ?? '',
      status: json['status'] ?? 'pending',
      notes: json['notes'] ?? '',
      category: json['category'] ?? 'VENUE',
      imageUrl: json['imageUrl'],
      rating: (json['rating'] ?? 0).toDouble(),
      reviewCount: json['reviewCount'] ?? 0,
      openStatus: json['openStatus'] ?? 'Open now',
      phone: json['phone'] ?? '',
      website: json['website'] ?? '',
      whatsapp: json['whatsapp'] ?? '',
      capacity: json['capacity'] ?? 0,
      capacityTier: json['capacityTier'] ?? '',
      price: (json['price'] ?? 0).toDouble(),
      latitude: json['latitude'] != null
          ? (json['latitude'] as num).toDouble()
          : null,
      longitude: json['longitude'] != null
          ? (json['longitude'] as num).toDouble()
          : null,
      isFavorite: json['isFavorite'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'location': location,
      'status': status,
      'notes': notes,
      'category': category,
      'imageUrl': imageUrl,
      'rating': rating,
      'reviewCount': reviewCount,
      'openStatus': openStatus,
      'phone': phone,
      'website': website,
      'whatsapp': whatsapp,
      'capacity': capacity,
      'capacityTier': capacityTier,
      'price': price,
      'latitude': latitude,
      'longitude': longitude,
      'isFavorite': isFavorite,
    };
  }

  VenueItemModel copyWith({
    String? id,
    String? title,
    String? location,
    String? status,
    String? notes,
    String? category,
    String? imageUrl,
    double? rating,
    int? reviewCount,
    String? openStatus,
    String? phone,
    String? website,
    String? whatsapp,
    int? capacity,
    String? capacityTier,
    double? price,
    double? latitude,
    double? longitude,
    bool? isFavorite,
  }) {
    return VenueItemModel(
      id: id ?? this.id,
      title: title ?? this.title,
      location: location ?? this.location,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      category: category ?? this.category,
      imageUrl: imageUrl ?? this.imageUrl,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      openStatus: openStatus ?? this.openStatus,
      phone: phone ?? this.phone,
      website: website ?? this.website,
      whatsapp: whatsapp ?? this.whatsapp,
      capacity: capacity ?? this.capacity,
      capacityTier: capacityTier ?? this.capacityTier,
      price: price ?? this.price,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }
}
