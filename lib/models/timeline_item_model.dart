class TimelineItemModel {
  final String id;
  final String title;
  final String location;
  final String time; // e.g., '08:30'
  final String amPm; // e.g., 'AM'
  final String? description;
  final bool isLive;
  final String type; // Determines color ('registration', 'ceremony', 'workshop', 'break', 'keynote', 'networking', 'general')
  final String? tag; // e.g., 'MUST SEE'
  final String date; // e.g., 'Oct 24, 2023'

  TimelineItemModel({
    required this.id,
    required this.title,
    required this.location,
    required this.time,
    required this.amPm,
    this.description,
    required this.isLive,
    required this.type,
    this.tag,
    required this.date,
  });

  factory TimelineItemModel.fromJson(Map<String, dynamic> json, String id) {
    return TimelineItemModel(
      id: id,
      title: json['title'] ?? '',
      location: json['location'] ?? '',
      time: json['time'] ?? '',
      amPm: json['amPm'] ?? '',
      description: json['description'],
      isLive: json['isLive'] ?? false,
      type: json['type'] ?? 'general',
      tag: json['tag'],
      date: json['date'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'location': location,
      'time': time,
      'amPm': amPm,
      'description': description,
      'isLive': isLive,
      'type': type,
      'tag': tag,
      'date': date,
    };
  }
}
