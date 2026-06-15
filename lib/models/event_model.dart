class EventModel {
  final String id;
  final String title;
  final String date;
  final String location;
  final int totalGuests;
  final double budget;
  final String invitationMessage;
  final String venueId;
  final String venueName;

  EventModel({
    required this.id,
    required this.title,
    required this.date,
    required this.location,
    required this.totalGuests,
    required this.budget,
    this.invitationMessage = '',
    this.venueId = '',
    this.venueName = '',
  });

  factory EventModel.fromJson(Map<String, dynamic> json, String id) {
    return EventModel(
      id: id,
      title: json['title'] ?? 'My Event',
      date: json['date'] ?? 'TBD',
      location: json['location'] ?? 'TBD',
      totalGuests: json['totalGuests'] ?? 0,
      budget: (json['budget'] ?? 0).toDouble(),
      invitationMessage: json['invitationMessage'] ?? '',
      venueId: json['venueId'] ?? '',
      venueName: json['venueName'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'date': date,
      'location': location,
      'totalGuests': totalGuests,
      'budget': budget,
      'invitationMessage': invitationMessage,
      if (venueId.isNotEmpty) 'venueId': venueId,
      if (venueName.isNotEmpty) 'venueName': venueName,
    };
  }
}
