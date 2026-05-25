class EventModel {
  final String id;
  final String title;
  final String date;
  final String location;
  final int totalGuests;
  final double budget;
  final String invitationMessage;

  EventModel({
    required this.id,
    required this.title,
    required this.date,
    required this.location,
    required this.totalGuests,
    required this.budget,
    this.invitationMessage = '',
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
    };
  }
}
