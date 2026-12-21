enum AccountKind { cash, bank, card, savings, other }

class MontraAccount {
  const MontraAccount({
    required this.id,
    required this.name,
    required this.kind,
    this.openingBalance = 0,
    this.currency = 'TND',
    this.isArchived = false,
  });

  final String id;
  final String name;
  final AccountKind kind;
  final double openingBalance;
  final String currency;
  final bool isArchived;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'kind': kind.name,
    'openingBalance': openingBalance,
    'currency': currency,
    'isArchived': isArchived,
  };

  factory MontraAccount.fromJson(Map<String, dynamic> json) => MontraAccount(
    id: json['id'] as String,
    name: json['name'] as String,
    kind: AccountKind.values.firstWhere(
      (value) => value.name == json['kind'],
      orElse: () => AccountKind.other,
    ),
    openingBalance: (json['openingBalance'] as num?)?.toDouble() ?? 0,
    currency: json['currency'] as String? ?? 'TND',
    isArchived: json['isArchived'] as bool? ?? false,
  );
}
