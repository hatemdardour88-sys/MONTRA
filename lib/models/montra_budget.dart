class MontraBudget {
  const MontraBudget({
    required this.id,
    required this.category,
    required this.monthlyLimit,
    this.month,
    this.year,
  });

  final String id;
  final String category;
  final double monthlyLimit;
  final int? month;
  final int? year;

  Map<String, Object?> toJson() => {
    'id': id,
    'category': category,
    'monthlyLimit': monthlyLimit,
    'month': month,
    'year': year,
  };

  factory MontraBudget.fromJson(Map<String, dynamic> json) => MontraBudget(
    id: json['id'] as String,
    category: json['category'] as String,
    monthlyLimit: (json['monthlyLimit'] as num).toDouble(),
    month: json['month'] as int?,
    year: json['year'] as int?,
  );
}
