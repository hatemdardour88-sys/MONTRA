import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/montra_account.dart';
import '../models/montra_budget.dart';
import '../models/montra_recurring.dart';
import '../models/montra_transaction.dart';
import '../models/montra_transfer.dart';

class MontraStore extends ChangeNotifier {
  MontraStore._(this._preferences, {required this.transactions, required this.accounts, required this.budgets, required this.recurring, required this.transfers, required this.isDark, required this.currency});
  static const _dataKey = 'montra.data.v2';
  static const _legacyTransactionsKey = 'montra.transactions.v1';
  static const _themeKey = 'montra.theme.dark';
  static const _currencyKey = 'montra.currency';
  static const backupFormat = 'montra-local-backup';
  static const backupVersion = 1;

  final SharedPreferences _preferences;
  final List<MontraTransaction> transactions;
  final List<MontraAccount> accounts;
  final List<MontraBudget> budgets;
  final List<MontraRecurring> recurring;
  final List<MontraTransfer> transfers;
  bool isDark;
  String currency;

  static Future<MontraStore> load() async {
    final prefs = await SharedPreferences.getInstance();
    final store = MontraStore._(prefs,
      transactions: [], accounts: [MontraAccount(id: 'cash', name: 'Cash', kind: AccountKind.cash)],
      budgets: [], recurring: [], transfers: [],
      isDark: prefs.getBool(_themeKey) ?? true,
      currency: prefs.getString(_currencyKey) ?? 'TND');
    final encoded = prefs.getString(_dataKey);
    if (encoded != null) {
      try { store._readData(Map<String, dynamic>.from(jsonDecode(encoded) as Map)); } catch (_) {}
    } else {
      final legacy = prefs.getString(_legacyTransactionsKey);
      if (legacy != null) {
        try {
          final list = jsonDecode(legacy) as List<dynamic>;
          store.transactions.addAll(list.map((e) => MontraTransaction.fromJson(Map<String, dynamic>.from(e as Map))));
        } catch (_) { store.transactions.clear(); }
      }
      await store._saveData();
    }
    if (store.accounts.isEmpty) store.accounts.add(MontraAccount(id: 'cash', name: 'Cash', kind: AccountKind.cash));
    return store;
  }

  double get totalIncome => transactions.where((t) => t.type == TransactionType.income).fold(0, (s,t) => s+t.amount);
  double get totalExpenses => transactions.where((t) => t.type == TransactionType.expense).fold(0, (s,t) => s+t.amount);
  double get balance => accounts.fold<double>(0, (s,a) => s+accountBalance(a.id));
  List<MontraTransaction> get latestTransactions => [...transactions]..sort((a,b) => b.date.compareTo(a.date));
  List<MontraAccount> get activeAccounts => accounts.where((a) => !a.isArchived).toList();

  double accountBalance(String id) {
    MontraAccount? account;
    for (final item in accounts) { if (item.id == id) { account = item; break; } }
    if (account == null) return 0;
    final activity = transactions.where((t) => t.accountId == id).fold<double>(0,(s,t)=>s+(t.type == TransactionType.income ? t.amount : -t.amount));
    final sent = transfers.where((t)=>t.fromAccountId==id).fold<double>(0,(s,t)=>s+t.amount);
    final received = transfers.where((t)=>t.toAccountId==id).fold<double>(0,(s,t)=>s+t.amount);
    return account.openingBalance+activity-sent+received;
  }

  double spentInCategory(String category,{DateTime? inMonth}) {
    final date=inMonth??DateTime.now();
    return transactions.where((t)=>t.type==TransactionType.expense&&t.category==category&&t.date.year==date.year&&t.date.month==date.month).fold<double>(0,(s,t)=>s+t.amount);
  }

  Future<void> addTransaction(MontraTransaction t) async {
    _validateAmount(t.amount);
    if (!accounts.any((a)=>a.id==t.accountId)) throw ArgumentError('Choose an existing account.');
    transactions.add(t); await _saveData(); notifyListeners();
  }
  Future<void> updateTransaction(MontraTransaction t) async {
    _validateAmount(t.amount);
    final i=transactions.indexWhere((x)=>x.id==t.id);
    if(i<0) throw ArgumentError('Transaction not found.');
    if(!accounts.any((a)=>a.id==t.accountId)) throw ArgumentError('Choose an existing account.');
    transactions[i]=t; await _saveData(); notifyListeners();
  }
  Future<void> deleteTransaction(String id) async {
    transactions.removeWhere((t)=>t.id==id); await _saveData(); notifyListeners();
  }

  Future<void> saveAccount(MontraAccount a) async {
    if(a.name.trim().isEmpty) throw ArgumentError('Account name is required.');
    final i=accounts.indexWhere((x)=>x.id==a.id);
    if(i<0) { accounts.add(a); } else { accounts[i]=a; }
    await _saveData(); notifyListeners();
  }
  Future<void> archiveAccount(String id) async {
    if(transactions.any((t)=>t.accountId==id)||transfers.any((t)=>t.fromAccountId==id||t.toAccountId==id)||recurring.any((r)=>r.accountId==id)) throw StateError('Move or remove this account’s activity before archiving it.');
    final i=accounts.indexWhere((a)=>a.id==id); if(i<0)return;
    final a=accounts[i];
    accounts[i]=MontraAccount(id:a.id,name:a.name,kind:a.kind,openingBalance:a.openingBalance,currency:a.currency,isArchived:true);
    await _saveData(); notifyListeners();
  }
  Future<void> addTransfer(MontraTransfer t) async {
    _validateAmount(t.amount);
    if(t.fromAccountId==t.toAccountId) throw ArgumentError('Choose two different accounts.');
    if(!accounts.any((a)=>a.id==t.fromAccountId&&!a.isArchived)||!accounts.any((a)=>a.id==t.toAccountId&&!a.isArchived)) throw ArgumentError('Both accounts must be active.');
    transfers.add(t); await _saveData(); notifyListeners();
  }

  Future<void> saveBudget(MontraBudget b) async {
    _validateAmount(b.monthlyLimit);
    if(b.category.trim().isEmpty) throw ArgumentError('Choose a category.');
    final i=budgets.indexWhere((x)=>x.id==b.id);
    if(i<0){budgets.add(b);}else{budgets[i]=b;}
    await _saveData();notifyListeners();
  }
  Future<void> deleteBudget(String id) async {
    budgets.removeWhere((b)=>b.id==id);await _saveData();notifyListeners();
  }
  Future<void> saveRecurring(MontraRecurring r) async {
    _validateAmount(r.amount);
    if(!accounts.any((a)=>a.id==r.accountId&&!a.isArchived))throw ArgumentError('Choose an active account.');
    final i=recurring.indexWhere((x)=>x.id==r.id);
    if(i<0){recurring.add(r);}else{recurring[i]=r;}
    await _saveData();notifyListeners();
  }
  Future<void> deleteRecurring(String id) async {
    recurring.removeWhere((r)=>r.id==id);await _saveData();notifyListeners();
  }

  Future<int> postDueRecurring({DateTime? through}) async {
    final now=through??DateTime.now(); var created=0;
    for(var i=0;i<recurring.length;i++){
      var rule=recurring[i]; if(!rule.isActive)continue;
      var due=rule.nextDue;
      while(!due.isAfter(now)){
        final id='recurring-${rule.id}-${due.microsecondsSinceEpoch}';
        if(!transactions.any((t)=>t.id==id)){
          transactions.add(MontraTransaction(id:id,title:rule.title,amount:rule.amount,category:rule.category,date:due,type:rule.type,accountId:rule.accountId,recurringId:rule.id));created++;
        }
        due=_nextDate(due,rule.frequency);
      }
      recurring[i]=MontraRecurring(id:rule.id,title:rule.title,amount:rule.amount,category:rule.category,type:rule.type,accountId:rule.accountId,frequency:rule.frequency,nextDue:due,isActive:rule.isActive);
    }
    if(created>0||recurring.isNotEmpty){await _saveData();notifyListeners();}
    return created;
  }

  String exportBackupJson()=>const JsonEncoder.withIndent('  ').convert({
    'format':backupFormat,'version':backupVersion,'exportedAt':DateTime.now().toUtc().toIso8601String(),
    'currency':currency,'isDark':isDark,
    'transactions':transactions.map((x)=>x.toJson()).toList(),
    'accounts':accounts.map((x)=>x.toJson()).toList(),
    'budgets':budgets.map((x)=>x.toJson()).toList(),
    'recurring':recurring.map((x)=>x.toJson()).toList(),
    'transfers':transfers.map((x)=>x.toJson()).toList(),
  });

  Future<void> importBackupJson(String source) async {
    final root=Map<String,dynamic>.from(jsonDecode(source) as Map);
    if(root['format']!=backupFormat||root['version']!=backupVersion)throw const FormatException('This is not a supported MONTRA backup.');
    List<T> decode<T>(String key,T Function(Map<String,dynamic>) factory){
      final raw=root[key];if(raw is! List)throw FormatException('Backup is missing $key.');
      return raw.map((e)=>factory(Map<String,dynamic>.from(e as Map))).toList();
    }
    final tx=decode('transactions',MontraTransaction.fromJson);
    final ac=decode('accounts',MontraAccount.fromJson);
    final bu=decode('budgets',MontraBudget.fromJson);
    final re=decode('recurring',MontraRecurring.fromJson);
    final tr=decode('transfers',MontraTransfer.fromJson);
    if(ac.isEmpty)throw const FormatException('Backup must contain at least one account.');
    for(final t in tx){_validateAmount(t.amount);if(!ac.any((a)=>a.id==t.accountId))throw const FormatException('A transaction references a missing account.');}
    for(final t in tr){_validateAmount(t.amount);if(t.fromAccountId==t.toAccountId||!ac.any((a)=>a.id==t.fromAccountId)||!ac.any((a)=>a.id==t.toAccountId))throw const FormatException('A transfer references an invalid account.');}
    for(final b in bu){_validateAmount(b.monthlyLimit);}
    for(final r in re){_validateAmount(r.amount);if(!ac.any((a)=>a.id==r.accountId))throw const FormatException('A recurring rule references a missing account.');}
    transactions..clear()..addAll(tx);accounts..clear()..addAll(ac);budgets..clear()..addAll(bu);recurring..clear()..addAll(re);transfers..clear()..addAll(tr);
    currency = root['currency'] as String? ?? currency;isDark=root['isDark'] as bool? ??isDark;
    await _preferences.setString(_currencyKey,currency);await _preferences.setBool(_themeKey,isDark);
    await _saveData();notifyListeners();
  }

  Future<void> toggleTheme() async {isDark=!isDark;await _preferences.setBool(_themeKey,isDark);notifyListeners();}
  Future<void> setCurrency(String value) async {currency=value;await _preferences.setString(_currencyKey,value);notifyListeners();}

  void _readData(Map<String,dynamic> root){
    final savedTransactions = _decodeList(root['transactions'],MontraTransaction.fromJson);
    final savedAccounts = _decodeList(root['accounts'],MontraAccount.fromJson);
    final savedBudgets = _decodeList(root['budgets'],MontraBudget.fromJson);
    final savedRecurring = _decodeList(root['recurring'],MontraRecurring.fromJson);
    final savedTransfers = _decodeList(root['transfers'],MontraTransfer.fromJson);
    transactions.addAll(savedTransactions);
    accounts..clear()..addAll(savedAccounts);
    budgets.addAll(savedBudgets);
    recurring.addAll(savedRecurring);
    transfers.addAll(savedTransfers);
  }
  List<T> _decodeList<T>(Object? raw,T Function(Map<String,dynamic>) factory){
    if(raw is! List)return [];
    return raw.map((e)=>factory(Map<String,dynamic>.from(e as Map))).toList();
  }
  Future<void> _saveData() async {
    await _preferences.setString(_dataKey,jsonEncode({
      'transactions':transactions.map((x)=>x.toJson()).toList(),
      'accounts':accounts.map((x)=>x.toJson()).toList(),
      'budgets':budgets.map((x)=>x.toJson()).toList(),
      'recurring':recurring.map((x)=>x.toJson()).toList(),
      'transfers':transfers.map((x)=>x.toJson()).toList(),
    }));
    await _preferences.remove(_legacyTransactionsKey);
  }
  static DateTime _nextDate(DateTime d,RecurrenceFrequency f){
    switch(f){
      case RecurrenceFrequency.weekly:return d.add(const Duration(days:7));
      case RecurrenceFrequency.monthly:
        final n=d.month==12?DateTime(d.year+1,1,1):DateTime(d.year,d.month+1,1);
        final last=DateTime(n.year,n.month+1,0).day;
        return DateTime(n.year,n.month,d.day.clamp(1,last).toInt(),d.hour,d.minute);
      case RecurrenceFrequency.yearly:
        final y=d.year+1;final last=DateTime(y,d.month+1,0).day;
        return DateTime(y,d.month,d.day.clamp(1,last).toInt(),d.hour,d.minute);
    }
  }
  static void _validateAmount(double amount){
    if(!amount.isFinite||amount<=0)throw ArgumentError('Amount must be a positive finite number.');
  }
}
