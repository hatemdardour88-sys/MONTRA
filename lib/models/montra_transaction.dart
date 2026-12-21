enum TransactionType { income, expense }

class MontraTransaction {
  const MontraTransaction({
    required this.id, required this.title, required this.amount,
    required this.category, required this.date, required this.type,
    this.accountId = 'cash', this.note = '', this.recurringId,
  });
  final String id, title, category, accountId, note;
  final double amount;
  final DateTime date;
  final TransactionType type;
  final String? recurringId;

  Map<String, Object?> toJson() => {
    'id': id, 'title': title, 'amount': amount, 'category': category,
    'date': date.toIso8601String(), 'type': type.name,
    'accountId': accountId, 'note': note, 'recurringId': recurringId,
  };

  factory MontraTransaction.fromJson(Map<String, dynamic> json) => MontraTransaction(
    id: json['id'] as String, title: json['title'] as String,
    amount: (json['amount'] as num).toDouble(),
    category: json['category'] as String,
    date: DateTime.parse(json['date'] as String),
    type: TransactionType.values.firstWhere((v) => v.name == json['type'], orElse: () => TransactionType.expense),
    accountId: json['accountId'] as String? ?? 'cash',
    note: json['note'] as String? ?? '',
    recurringId: json['recurringId'] as String?,
  );
}
