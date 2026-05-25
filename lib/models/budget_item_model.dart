class BudgetItemModel {
  final String id;
  final String category;
  final String title;
  final String subtitle;
  final double amount;
  final String status; // 'Paid', 'Unpaid'

  BudgetItemModel({
    required this.id,
    required this.category,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.status,
  });

  factory BudgetItemModel.fromJson(Map<String, dynamic> json, String id) {
    return BudgetItemModel(
      id: id,
      category: json['category'] ?? 'MISC',
      title: json['title'] ?? '',
      subtitle: json['subtitle'] ?? '',
      amount: (json['amount'] ?? 0).toDouble(),
      status: json['status'] ?? 'Unpaid',
    );
  }

  bool get isPaid => status.toLowerCase() == 'paid';

  Map<String, dynamic> toJson() {
    return {
      'category': category,
      'title': title,
      'subtitle': subtitle,
      'amount': amount,
      'status': status,
    };
  }
}
