import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:montra/data/montra_store.dart';
import 'package:montra/models/montra_account.dart';
import 'package:montra/models/montra_budget.dart';
import 'package:montra/models/montra_recurring.dart';
import 'package:montra/models/montra_transaction.dart';
import 'package:montra/models/montra_transfer.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('new install starts empty and creates a local cash account', () async {
    final store = await MontraStore.load();
    expect(store.transactions, isEmpty);
    expect(store.activeAccounts.single.id, 'cash');
    expect(store.balance, 0);
  });

  test('account transfers change account balances but not income or expenses', () async {
    final store = await MontraStore.load();
    await store.saveAccount(const MontraAccount(
      id: 'bank', name: 'Bank', kind: AccountKind.bank, openingBalance: 250));
    await store.addTransfer(MontraTransfer(
      id: 'transfer-1', fromAccountId: 'cash', toAccountId: 'bank',
      amount: 80, date: DateTime.utc(2026, 12, 12)));
    expect(store.accountBalance('cash'), -80);
    expect(store.accountBalance('bank'), 330);
    expect(store.totalIncome, 0);
    expect(store.totalExpenses, 0);
    expect(store.balance, 250);
  });

  test('monthly budgets and recurring rules persist in local backup', () async {
    final store = await MontraStore.load();
    await store.saveBudget(const MontraBudget(
      id: 'food-2026-12', category: 'Food', monthlyLimit: 500, month: 12, year: 2026));
    await store.saveRecurring(MontraRecurring(
      id: 'rent', title: 'Rent', amount: 700, category: 'Housing',
      type: TransactionType.expense, accountId: 'cash',
      frequency: RecurrenceFrequency.monthly,
      nextDue: DateTime.utc(2026, 12, 1)));
    final backup = store.exportBackupJson();

    SharedPreferences.setMockInitialValues({});
    final restored = await MontraStore.load();
    await restored.importBackupJson(backup);
    expect(restored.budgets.single.monthlyLimit, 500);
    expect(restored.recurring.single.title, 'Rent');
    expect(restored.accounts.single.id, 'cash');
  });

  test('recurring posting catches up missed periods exactly once', () async {
    final store = await MontraStore.load();
    await store.saveRecurring(MontraRecurring(
      id: 'salary', title: 'Salary', amount: 1200, category: 'Income',
      type: TransactionType.income, accountId: 'cash',
      frequency: RecurrenceFrequency.monthly,
      nextDue: DateTime(2026, 10, 15)));
    final first = await store.postDueRecurring(through: DateTime(2026, 12, 20));
    final second = await store.postDueRecurring(through: DateTime(2026, 12, 20));
    expect(first, 3);
    expect(second, 0);
    expect(store.totalIncome, 3600);
    expect(store.recurring.single.nextDue, DateTime(2027, 1, 15));
  });

  test('edited transactions replace the original record and persist', () async {
    final store = await MontraStore.load();
    final original = MontraTransaction(
      id: 'editable', title: 'Lunch', amount: 12, category: 'Food',
      date: DateTime.utc(2026, 12, 10), type: TransactionType.expense);
    await store.addTransaction(original);
    await store.updateTransaction(MontraTransaction(
      id: original.id, title: 'Groceries', amount: 24,
      category: 'Shopping', date: original.date,
      type: TransactionType.expense, accountId: original.accountId));
    expect(store.transactions, hasLength(1));
    expect(store.transactions.single.title, 'Groceries');
    expect(store.totalExpenses, 24);

    final reloaded = await MontraStore.load();
    expect(reloaded.transactions.single.amount, 24);
    expect(reloaded.transactions.single.category, 'Shopping');
  });

  test('invalid backup is rejected without replacing existing data', () async {
    final store = await MontraStore.load();
    await store.addTransaction(MontraTransaction(
      id: 'one', title: 'Lunch', amount: 10, category: 'Food',
      date: DateTime.utc(2026, 12, 12), type: TransactionType.expense));
    await expectLater(store.importBackupJson('{"format":"wrong","version":1}'),
      throwsFormatException);
    expect(store.transactions.single.id, 'one');
  });
}
