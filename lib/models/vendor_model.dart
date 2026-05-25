class VendorModel {
  final String id;
  final String name;
  final String category;
  final String status;
  final String detailText;
  final String? contactName;
  final String? email;
  final String? phone;
  final double? estimatedBudget;
  final String? eventDate;
  final String? paymentStatus;
  final String? notes;

  VendorModel({
    required this.id,
    required this.name,
    required this.category,
    required this.status,
    required this.detailText,
    this.contactName,
    this.email,
    this.phone,
    this.estimatedBudget,
    this.eventDate,
    this.paymentStatus,
    this.notes,
  });

  /// Legacy Firestore values (`draft`, `paid`) map to current workflow.
  String get normalizedStatus {
    switch (status.toLowerCase()) {
      case 'draft':
        return 'inquiry';
      case 'paid':
        return 'confirmed';
      default:
        return status.toLowerCase();
    }
  }

  bool get isInquiry => normalizedStatus == 'inquiry';

  bool get isContacted => normalizedStatus == 'contacted';

  bool get isBooked =>
      normalizedStatus == 'confirmed' || normalizedStatus == 'booked';

  /// Pending tab: still inquiring or waiting after contact.
  bool get isPending => isInquiry || isContacted;

  /// Label shown in UI (not payment-related).
  String get displayStatusLabel {
    if (isBooked) return 'Booked';
    if (isContacted) return 'Contacted';
    if (isInquiry) return 'Inquiry';
    final s = status.trim();
    if (s.isEmpty) return 'Inquiry';
    return s[0].toUpperCase() + s.substring(1).toLowerCase();
  }

  factory VendorModel.fromJson(Map<String, dynamic> json, String id) {
    return VendorModel(
      id: id,
      name: json['name'] ?? '',
      category: json['category'] ?? '',
      status: json['status'] ?? 'inquiry',
      detailText: json['detailText'] ?? '',
      contactName: json['contactName'],
      email: json['email'],
      phone: json['phone'],
      estimatedBudget: json['estimatedBudget'] != null
          ? (json['estimatedBudget'] as num).toDouble()
          : null,
      eventDate: json['eventDate'],
      paymentStatus: json['paymentStatus'],
      notes: json['notes'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'category': category,
      'status': status,
      'detailText': detailText,
      'contactName': contactName,
      'email': email,
      'phone': phone,
      'estimatedBudget': estimatedBudget,
      'eventDate': eventDate,
      'paymentStatus': paymentStatus,
      'notes': notes,
    };
  }
}
