class TaskModel {
  final String id;
  final String title;
  final String description;
  final String dueDate; // e.g., 'Oct 24'
  final String status; // 'Pending', 'Action Needed', 'Completed'
  final String priority; // 'High', 'Normal', 'Low'
  final bool isCompleted;
  final String category;
  final String? completedDate; // e.g., 'Oct 10'

  TaskModel({
    required this.id,
    required this.title,
    required this.description,
    required this.dueDate,
    required this.status,
    required this.priority,
    required this.isCompleted,
    this.category = 'General',
    this.completedDate,
  });

  factory TaskModel.fromJson(Map<String, dynamic> json, String id) {
    return TaskModel(
      id: id,
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      dueDate: json['dueDate'] ?? '',
      status: json['status'] ?? 'Pending',
      priority: json['priority'] ?? 'Normal',
      isCompleted: json['isCompleted'] ?? false,
      category: json['category'] ?? 'General',
      completedDate: json['completedDate'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'description': description,
      'dueDate': dueDate,
      'status': status,
      'priority': priority,
      'isCompleted': isCompleted,
      'category': category,
      'completedDate': completedDate,
    };
  }
}
