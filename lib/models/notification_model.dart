import 'package:cloud_firestore/cloud_firestore.dart';

class AppNotificationModel {
  final String id;
  final String userId;
  final String type;
  final String guestId;
  final String guestName;
  final String eventName;
  final int additionalGuests;
  final double amount;
  final String message;
  final String? vendorStatus;
  final bool isRead;
  final bool isDismissed;
  final DateTime createdAt;

  AppNotificationModel({
    required this.id,
    required this.userId,
    required this.type,
    required this.guestId,
    required this.guestName,
    required this.eventName,
    this.additionalGuests = 0,
    this.amount = 0,
    this.message = '',
    this.vendorStatus,
    this.isRead = false,
    this.isDismissed = false,
    required this.createdAt,
  });

  String get displayTitle => guestName;
  String get displaySubtitle =>
      message.isNotEmpty ? message : eventName;
  bool get isRsvp =>
      type == 'rsvp_pending' ||
      type == 'rsvp_declined' ||
      type == 'rsvp_accepted';
  bool get isBudget =>
      type == 'budget_pending' || type == 'budget_exceeded';
  bool get isVenue => type == 'venue_pending';
  bool get isVendor => type == 'vendor_pending';

  static String? _normalizeVendorStatus(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    switch (raw.trim().toLowerCase()) {
      case 'draft':
        return 'inquiry';
      case 'paid':
        return 'confirmed';
      default:
        return raw.trim().toLowerCase();
    }
  }

  /// Normalized vendor workflow status (inquiry, contacted, confirmed, etc.).
  String? get resolvedVendorStatus {
    if (!isVendor) return null;
    final fromField = _normalizeVendorStatus(vendorStatus);
    if (fromField != null) return fromField;
    const separator = ' • ';
    final index = message.lastIndexOf(separator);
    if (index == -1) return null;
    return _normalizeVendorStatus(
      message.substring(index + separator.length).trim(),
    );
  }

  /// Vendor alerts only for inquiry / contacted (not booked / confirmed).
  bool get isVendorInquiryOrContacted {
    if (!isVendor) return false;
    final status = resolvedVendorStatus;
    if (status == null) return true;
    return status == 'inquiry' || status == 'contacted';
  }

  factory AppNotificationModel.fromJson(Map<String, dynamic> json, String id) {
    DateTime createdAt = DateTime.now();
    final rawCreatedAt = json['createdAt'];
    if (rawCreatedAt is Timestamp) {
      createdAt = rawCreatedAt.toDate();
    } else if (rawCreatedAt is String) {
      createdAt = DateTime.tryParse(rawCreatedAt) ?? DateTime.now();
    }

    return AppNotificationModel(
      id: id,
      userId: json['userId'] ?? '',
      type: json['type'] ?? 'rsvp_pending',
      guestId: json['guestId'] ?? json['relatedId'] ?? '',
      guestName: json['guestName'] ?? json['title'] ?? '',
      eventName: json['eventName'] ?? '',
      additionalGuests: json['additionalGuests'] ?? 0,
      amount: (json['amount'] ?? 0).toDouble(),
      message: json['message'] ?? json['subtitle'] ?? '',
      vendorStatus: json['vendorStatus'] as String?,
      isRead: json['isRead'] ?? false,
      isDismissed: json['isDismissed'] ?? false,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'type': type,
      'guestId': guestId,
      'relatedId': guestId,
      'guestName': guestName,
      'title': guestName,
      'eventName': eventName,
      'additionalGuests': additionalGuests,
      'amount': amount,
      'message': message,
      'subtitle': message,
      if (vendorStatus != null) 'vendorStatus': vendorStatus,
      'isRead': isRead,
      'isDismissed': isDismissed,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
