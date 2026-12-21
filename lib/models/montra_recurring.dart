import 'montra_transaction.dart';

enum RecurrenceFrequency { weekly, monthly, yearly }

class MontraRecurring {
  const MontraRecurring({
    required this.id,
    required this.title,
    required this.amount,
    required this.category,
    required this.type,
    required this.accountId,
    required this.frequency,
    required this.nextDue,
    this.isActive = true,
  });

  final String id;
  final String title;
  final double amount;
  final String category;
  final TransactionType type;
  final String accountId;
  final RecurrenceFrequency frequency;
  final DateTime nextDue;
  final bool isActive;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'amount': amount,
    'category': category,
    'type': type.name,
    'accountId': accountId,
    'frequency': frequency.name,
    'nextDue': nextDue.toIso8601String(),
    'isActive': isActive,
  };

  factory MontraRecurring.fromJson(Map<String, dynamic> json) => MontraRecurring(
    id: json['id'] as String,
    title: json['title'] as String,
    amount: (json['amount'] as num).toDouble(),
    category: json['category'] as String,
    type: TransactionType.values.firstWhere(
      (value) => value.name == json['type'],
      orElse: () => TransactionType.expense,
    ),
    accountId: json['accountId'] as String? ?? 'cash',
    frequency: RecurrenceFrequency.values.firstWhere(
      (value) => value.name == json['frequency'],
      orElse: () => RecurrenceFrequency.monthly,
    ),
    nextDue: DateTime.parse(json['nextDue'] as String),
    isActive: json['isActive'] as bool? ?? true,
  );
}
