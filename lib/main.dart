import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';
import 'data/montra_store.dart';
import 'models/montra_transaction.dart';
import 'models/montra_account.dart';
import 'models/montra_budget.dart';
import 'models/montra_recurring.dart';
import 'models/montra_transfer.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await MontraStore.load();
  await store.postDueRecurring();
  runApp(MontraApp(store: store));
}

String money(MontraStore store, num amount) => NumberFormat.currency(
  name: store.currency, symbol: store.currency,
  decimalDigits: store.currency == 'TND' ? 3 : 2,
).format(amount);

class MontraApp extends StatelessWidget {
  const MontraApp({super.key, required this.store});
  final MontraStore store;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (context, _) {
      final dark = store.isDark;
      final scheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFF9BE3C0),
        brightness: dark ? Brightness.dark : Brightness.light,
      );
      return MaterialApp(
        title: 'MONTRA',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: scheme.copyWith(
            primary: const Color(0xFF9BE3C0),
            surface: dark ? const Color(0xFF191F1B) : Colors.white,
          ),
          scaffoldBackgroundColor: dark ? const Color(0xFF101412) : const Color(0xFFF5F6F2),
          dividerColor: dark ? Colors.white12 : Colors.black12,
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: dark ? const Color(0xFF202722) : const Color(0xFFEEF0EB),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          ),
        ),
        home: MontraShell(store: store),
      );
    },
  );
}

class MontraShell extends StatefulWidget {
  const MontraShell({super.key, required this.store});
  final MontraStore store;
  @override
  State<MontraShell> createState() => _MontraShellState();
}

class _MontraShellState extends State<MontraShell> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      OverviewPage(store: widget.store, onSeeAll: () => setState(() => tab = 1)),
      ActivityPage(store: widget.store),
      BudgetsPage(store: widget.store),
      AccountsPage(store: widget.store),
      RecurringPage(store: widget.store),
    ];
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: tab, children: pages)),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showAddTransaction(context, widget.store),
        backgroundColor: const Color(0xFF9BE3C0),
        foregroundColor: const Color(0xFF142019),
        child: const Icon(Icons.add_rounded, size: 27),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (value) => setState(() => tab = value),
        height: 68,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.grid_view_rounded), label: 'Overview'),
          NavigationDestination(icon: Icon(Icons.swap_vert_rounded), label: 'Activity'),
          NavigationDestination(icon: Icon(Icons.pie_chart_outline_rounded), label: 'Budgets'),
          NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), label: 'Accounts'),
          NavigationDestination(icon: Icon(Icons.event_repeat_rounded), label: 'Recurring'),
        ],
      ),
    );
  }
}

class OverviewPage extends StatelessWidget {
  const OverviewPage({super.key, required this.store, required this.onSeeAll});
  final MontraStore store;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recent = store.latestTransactions.take(4).toList();
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 8),
        child: Row(children: [
          Container(
            width: 34, height: 34,
            decoration: BoxDecoration(color: const Color(0xFF9BE3C0), borderRadius: BorderRadius.circular(11)),
            child: const Icon(Icons.auto_graph_rounded, color: Color(0xFF142019), size: 21),
          ),
          const SizedBox(width: 10),
          Text('MONTRA', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900, letterSpacing: 2.2)),
          const Spacer(),
          IconButton(tooltip: 'Settings', onPressed: () => showSettings(context, store), icon: const Icon(Icons.tune_rounded)),
          CircleAvatar(radius: 18, backgroundColor: theme.colorScheme.surfaceContainerHighest, child: const Icon(Icons.person_outline_rounded, size: 19)),
        ]),
      )),
      SliverToBoxAdapter(child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
        child: _BalanceCard(store: store),
      )),
      SliverToBoxAdapter(child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(children: [
          Expanded(child: _MetricCard(label: 'INCOME', value: money(store, store.totalIncome), icon: Icons.south_west_rounded, positive: true)),
          const SizedBox(width: 12),
          Expanded(child: _MetricCard(label: 'EXPENSES', value: money(store, store.totalExpenses), icon: Icons.north_east_rounded, positive: false)),
        ]),
      )),
      SliverToBoxAdapter(child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 10),
        child: Row(children: [
          Text('Spending overview', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const Spacer(),
          Text('THIS WEEK', style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.3, color: theme.colorScheme.onSurfaceVariant)),
        ]),
      )),
      SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: _WeeklyChart(store: store))),
      SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(20, 14, 20, 0), child: _CategoryBreakdown(store: store))),
      SliverToBoxAdapter(child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 18, 8),
        child: Row(children: [
          Text('Recent activity', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const Spacer(),
          TextButton(onPressed: onSeeAll, child: const Text('See all')),
        ]),
      )),
      if (recent.isEmpty)
        const SliverToBoxAdapter(child: _EmptyState(message: 'Your transactions will appear here.'))
      else
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          sliver: SliverList(delegate: SliverChildBuilderDelegate(
            (context, index) => TransactionTile(store: store, transaction: recent[index]),
            childCount: recent.length,
          )),
        ),
    ]);
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.store});
  final MontraStore store;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(25),
      color: const Color(0xFF202B25),
      border: Border.all(color: const Color(0xFF35463B)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: const [
        Text('TOTAL BALANCE', style: TextStyle(color: Color(0xFFB7C5BB), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.5)),
        Spacer(),
        Text('PERSONAL', style: TextStyle(color: Color(0xFFD8E4DB), fontSize: 9, letterSpacing: 1.1, fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 13),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(money(store, store.balance), style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -.9)),
      ),
      const SizedBox(height: 22),
      const Row(children: [
        Icon(Icons.trending_up_rounded, color: Color(0xFF9BE3C0), size: 18),
        SizedBox(width: 7),
        Text('Your money, in one place', style: TextStyle(color: Color(0xFFB7C5BB), fontSize: 12)),
      ]),
    ]),
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.label, required this.value, required this.icon, required this.positive});
  final String label, value;
  final IconData icon;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = positive ? const Color(0xFF8BD6AE) : const Color(0xFFE6A18D);
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: theme.colorScheme.surface, borderRadius: BorderRadius.circular(19), border: Border.all(color: theme.dividerColor.withValues(alpha: .35))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: tint, size: 17),
          const SizedBox(width: 7),
          Text(label, style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.1, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurfaceVariant)),
        ]),
        const SizedBox(height: 13),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
      ]),
    );
  }
}

class _WeeklyChart extends StatelessWidget {
  const _WeeklyChart({required this.store});
  final MontraStore store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day).subtract(const Duration(days: 6));
    final values = List<double>.generate(7, (index) {
      final day = start.add(Duration(days: index));
      return store.transactions.where((item) =>
        item.type == TransactionType.expense &&
        item.date.year == day.year && item.date.month == day.month && item.date.day == day.day
      ).fold<double>(0, (sum, item) => sum + item.amount);
    });
    final maximum = values.fold<double>(0, (current, value) => value > current ? value : current);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
      decoration: BoxDecoration(color: theme.colorScheme.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: theme.dividerColor.withValues(alpha: .35))),
      child: SizedBox(height: 112, child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: List.generate(7, (index) {
          final day = start.add(Duration(days: index));
          final isToday = index == 6;
          final factor = maximum == 0 ? 0.025 : (values[index] / maximum).clamp(0.025, 1.0).toDouble();
          return Expanded(child: Column(children: [
            Expanded(child: Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                heightFactor: factor,
                child: Container(width: 13, decoration: BoxDecoration(
                  color: isToday ? const Color(0xFF9BE3C0) : theme.colorScheme.onSurface.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(9),
                )),
              ),
            )),
            const SizedBox(height: 9),
            Text(DateFormat('EE').format(day).substring(0, 1), style: theme.textTheme.labelSmall?.copyWith(color: isToday ? const Color(0xFF9BE3C0) : theme.colorScheme.onSurfaceVariant)),
          ]));
        }),
      )),
    );
  }
}

class _CategoryBreakdown extends StatelessWidget {
  const _CategoryBreakdown({required this.store});
  final MontraStore store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedBuilder(animation: store, builder: (context, _) {
      final now = DateTime.now();
      final totals = <String, double>{};
      for (final item in store.transactions) {
        if (item.type != TransactionType.expense ||
            item.date.year != now.year || item.date.month != now.month) continue;
        totals.update(item.category, (value) => value + item.amount, ifAbsent: () => item.amount);
      }
      final entries = totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      final maximum = entries.isEmpty ? 0.0 : entries.first.value;
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: theme.colorScheme.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: theme.dividerColor.withValues(alpha: .35))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('This month by category', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          if (entries.isEmpty)
            Text('Your category breakdown will appear after you add expenses this month.', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant))
          else
            ...entries.take(5).map((entry) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(children: [
                Row(children: [
                  Expanded(child: Text(entry.key, style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600))),
                  Text(money(store, entry.value), style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 7),
                ClipRRect(borderRadius: BorderRadius.circular(12), child: LinearProgressIndicator(
                  value: entry.value / maximum, minHeight: 5,
                  backgroundColor: theme.colorScheme.onSurface.withValues(alpha: .07),
                  color: const Color(0xFF9BE3C0),
                )),
              ]),
            )),
        ]),
      );
    });
  }
}

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key, required this.store});
  final MontraStore store;
  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  String query = '';
  String filter = 'All';
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final normalizedQuery = query.trim().toLowerCase();
    final items = widget.store.latestTransactions.where((item) {
      final matchesQuery = normalizedQuery.isEmpty ||
        item.title.toLowerCase().contains(normalizedQuery) ||
        item.category.toLowerCase().contains(normalizedQuery) ||
        item.note.toLowerCase().contains(normalizedQuery);
      final matchesType = filter == 'All' ||
        (filter == 'Income' && item.type == TransactionType.income) ||
        (filter == 'Expenses' && item.type == TransactionType.expense);
      return matchesQuery && matchesType;
    }).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.fromLTRB(22, 24, 22, 16), child: Text('Activity', style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800))),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: TextField(
        onChanged: (value) => setState(() => query = value),
        decoration: const InputDecoration(hintText: 'Search transactions', prefixIcon: Icon(Icons.search_rounded)),
      )),
      const SizedBox(height: 12),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'All', label: Text('All')),
          ButtonSegment(value: 'Income', label: Text('Income')),
          ButtonSegment(value: 'Expenses', label: Text('Expenses')),
        ],
        selected: {filter},
        onSelectionChanged: (values) => setState(() => filter = values.first),
      )),
      const SizedBox(height: 12),
      Expanded(child: items.isEmpty
        ? const _EmptyState(message: 'No transactions match these filters.')
        : ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 90),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 3),
            itemBuilder: (context, index) => TransactionTile(store: widget.store, transaction: items[index]),
          )),
    ]);
  }
}

class BudgetsPage extends StatelessWidget {
  const BudgetsPage({super.key, required this.store});
  final MontraStore store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    return AnimatedBuilder(animation: store, builder: (context, _) {
      final budgets = store.budgets.where((b) =>
        (b.month == null || b.month == now.month) &&
        (b.year == null || b.year == now.year)).toList();
      return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 90),
      children: [
        Row(children: [
          Expanded(child: Text('Budgets', style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800))),
          FilledButton.icon(onPressed: () => showBudgetEditor(context, store), icon: const Icon(Icons.add_rounded), label: const Text('New')),
        ]),
        const SizedBox(height: 7),
        Text('Monthly limits based on your actual expenses.', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 22),
        if (budgets.isEmpty)
          const _EmptyState(message: 'No budgets yet. Create a category limit to start tracking your spending.')
        else
          ...budgets.map((budget) {
            final spent = store.spentInCategory(budget.category, inMonth: now);
            final progress = (spent / budget.monthlyLimit).clamp(0.0, 1.0).toDouble();
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(color: theme.colorScheme.surface, borderRadius: BorderRadius.circular(19), border: Border.all(color: theme.dividerColor.withValues(alpha: .35))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(budget.category, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                  Text(money(store, spent) + ' / ' + money(store, budget.monthlyLimit), style: theme.textTheme.labelMedium),
                  PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'edit') showBudgetEditor(context, store, budget);
                      if (value == 'delete') store.deleteBudget(budget.id);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ]),
                const SizedBox(height: 12),
                ClipRRect(borderRadius: BorderRadius.circular(20), child: LinearProgressIndicator(
                  value: progress, minHeight: 7,
                  backgroundColor: theme.colorScheme.onSurface.withValues(alpha: .08),
                  color: progress >= .9 ? const Color(0xFFE6A18D) : const Color(0xFF9BE3C0),
                )),
                const SizedBox(height: 8),
                Text(progress >= 1 ? 'Over budget by ' + money(store, spent - budget.monthlyLimit) :
                  money(store, budget.monthlyLimit - spent) + ' remaining',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ]),
            );
          }),
      ],
    );
    });
  }
}

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key, required this.store});
  final MontraStore store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedBuilder(animation: store, builder: (context, _) => ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 90),
      children: [
        Row(children: [
          Expanded(child: Text('Accounts', style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800))),
          IconButton(onPressed: () => showAccountEditor(context, store), icon: const Icon(Icons.add_circle_outline_rounded), tooltip: 'Add account'),
        ]),
        const SizedBox(height: 7),
        Text('Cash, bank accounts, cards and savings.', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 16),
        FilledButton.tonalIcon(onPressed: () => showTransferEditor(context, store), icon: const Icon(Icons.swap_horiz_rounded), label: const Text('Transfer between accounts')),
        const SizedBox(height: 14),
        ...store.activeAccounts.map((account) => Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(color: theme.colorScheme.surface, borderRadius: BorderRadius.circular(19), border: Border.all(color: theme.dividerColor.withValues(alpha: .35))),
          child: Row(children: [
            Container(width: 44, height: 44, decoration: BoxDecoration(color: const Color(0xFF9BE3C0).withValues(alpha: .15), borderRadius: BorderRadius.circular(14)), child: Icon(_accountIcon(account.kind), color: const Color(0xFF79C69C))),
            const SizedBox(width: 13),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(account.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(account.kind.name.toUpperCase(), style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant, letterSpacing: .8)),
            ])),
            Text(money(store, store.accountBalance(account.id)), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          ]),
        )),
        const SizedBox(height: 8),
        Text('Transfers move money between accounts without counting as income or spending.', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ],
    ));
  }
}

class RecurringPage extends StatelessWidget {
  const RecurringPage({super.key, required this.store});
  final MontraStore store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedBuilder(animation: store, builder: (context, _) => ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 90),
      children: [
        Row(children: [
          Expanded(child: Text('Recurring', style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800))),
          FilledButton.icon(onPressed: () => showRecurringEditor(context, store), icon: const Icon(Icons.add_rounded), label: const Text('New')),
        ]),
        const SizedBox(height: 7),
        Text('Scheduled income and expenses, recorded locally.', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 20),
        if (store.recurring.isEmpty)
          const _EmptyState(message: 'No recurring transactions. Add rent, subscriptions, bills or salary.'),
        ...store.recurring.map((rule) => Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: theme.colorScheme.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: theme.dividerColor.withValues(alpha: .35))),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(rule.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(rule.frequency.name + ' · next ' + DateFormat.yMMMd().format(rule.nextDue), style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 5),
              Text((rule.type == TransactionType.income ? '+' : '−') + money(store, rule.amount), style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
            ])),
            Switch(value: rule.isActive, onChanged: (value) => store.saveRecurring(MontraRecurring(
              id: rule.id, title: rule.title, amount: rule.amount, category: rule.category,
              type: rule.type, accountId: rule.accountId, frequency: rule.frequency,
              nextDue: rule.nextDue, isActive: value))),
            IconButton(onPressed: () => store.deleteRecurring(rule.id), icon: const Icon(Icons.delete_outline_rounded)),
          ]),
        )),
        const SizedBox(height: 8),
        Text('Due entries are added to your transaction history when MONTRA opens. Review them like any other transaction.', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ],
    ));
  }
}

IconData _accountIcon(AccountKind kind) => switch (kind) {
  AccountKind.cash => Icons.payments_outlined,
  AccountKind.bank => Icons.account_balance_outlined,
  AccountKind.card => Icons.credit_card_outlined,
  AccountKind.savings => Icons.savings_outlined,
  AccountKind.other => Icons.wallet_outlined,
};

Future<void> showBudgetEditor(BuildContext context, MontraStore store, [MontraBudget? existing]) async {
  final amount = TextEditingController(text: existing?.monthlyLimit.toString() ?? '');
  var category = existing?.category ?? 'Food';
  const categories = ['Food', 'Transport', 'Bills', 'Shopping', 'Health', 'Housing', 'Entertainment', 'Other'];
  await showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (context, setState) => AlertDialog(
    title: Text(existing == null ? 'New budget' : 'Edit budget'),
    content: Column(mainAxisSize: MainAxisSize.min, children: [
      DropdownButtonFormField<String>(value: category, decoration: const InputDecoration(labelText: 'Category'), items: categories.map((x) => DropdownMenuItem(value: x, child: Text(x))).toList(), onChanged: (x) { if (x != null) setState(() => category = x); }),
      const SizedBox(height: 12),
      TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Monthly limit (' + store.currency + ')')),
    ]),
    actions: [
      TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
      FilledButton(onPressed: () async {
        final value = double.tryParse(amount.text.trim().replaceAll(',', '.'));
        if (value == null || !value.isFinite || value <= 0) return;
        await store.saveBudget(MontraBudget(id: existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(), category: category, monthlyLimit: value));
        if (dialogContext.mounted) Navigator.pop(dialogContext);
      }, child: const Text('Save')),
    ],
  )));
  amount.dispose();
}

Future<void> showAccountEditor(BuildContext context, MontraStore store) async {
  final name = TextEditingController();
  final opening = TextEditingController(text: '0');
  var kind = AccountKind.bank;
  await showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (context, setState) => AlertDialog(
    title: const Text('Add account'),
    content: Column(mainAxisSize: MainAxisSize.min, children: [
      TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Account name')),
      const SizedBox(height: 12),
      DropdownButtonFormField<AccountKind>(value: kind, decoration: const InputDecoration(labelText: 'Type'), items: AccountKind.values.map((x) => DropdownMenuItem(value: x, child: Text(x.name))).toList(), onChanged: (x) { if (x != null) setState(() => kind = x); }),
      const SizedBox(height: 12),
      TextField(controller: opening, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: InputDecoration(labelText: 'Opening balance (' + store.currency + ')')),
    ]),
    actions: [
      TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
      FilledButton(onPressed: () async {
        final value = double.tryParse(opening.text.trim().replaceAll(',', '.'));
        if (name.text.trim().isEmpty || value == null || !value.isFinite) return;
        await store.saveAccount(MontraAccount(id: DateTime.now().microsecondsSinceEpoch.toString(), name: name.text.trim(), kind: kind, openingBalance: value, currency: store.currency));
        if (dialogContext.mounted) Navigator.pop(dialogContext);
      }, child: const Text('Create')),
    ],
  )));
  name.dispose(); opening.dispose();
}

Future<void> showTransferEditor(BuildContext context, MontraStore store) async {
  final accounts = store.activeAccounts;
  if (accounts.length < 2) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add another account before making a transfer.')));
    return;
  }
  final amount = TextEditingController();
  var from = accounts.first.id;
  var to = accounts[1].id;
  await showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (context, setState) => AlertDialog(
    title: const Text('Transfer money'),
    content: Column(mainAxisSize: MainAxisSize.min, children: [
      DropdownButtonFormField<String>(value: from, decoration: const InputDecoration(labelText: 'From'), items: accounts.map((a) => DropdownMenuItem(value: a.id, child: Text(a.name))).toList(), onChanged: (x) { if (x != null) setState(() { from = x; if (to == from) to = accounts.firstWhere((a) => a.id != from).id; }); }),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(value: to, decoration: const InputDecoration(labelText: 'To'), items: accounts.map((a) => DropdownMenuItem(value: a.id, child: Text(a.name))).toList(), onChanged: (x) { if (x != null) setState(() => to = x); }),
      const SizedBox(height: 10),
      TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Amount (' + store.currency + ')')),
    ]),
    actions: [
      TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
      FilledButton(onPressed: () async {
        final value = double.tryParse(amount.text.trim().replaceAll(',', '.'));
        if (value == null || !value.isFinite || value <= 0 || from == to) return;
        await store.addTransfer(MontraTransfer(id: DateTime.now().microsecondsSinceEpoch.toString(), fromAccountId: from, toAccountId: to, amount: value, date: DateTime.now()));
        if (dialogContext.mounted) Navigator.pop(dialogContext);
      }, child: const Text('Transfer')),
    ],
  )));
  amount.dispose();
}

Future<void> showRecurringEditor(BuildContext context, MontraStore store) async {
  final title = TextEditingController();
  final amount = TextEditingController();
  const categories = ['Food', 'Transport', 'Bills', 'Shopping', 'Health', 'Housing', 'Entertainment', 'Income', 'Other'];
  var category = 'Bills';
  var type = TransactionType.expense;
  var frequency = RecurrenceFrequency.monthly;
  var accountId = store.activeAccounts.first.id;
  var nextDue = DateTime.now();
  await showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (context, setState) => AlertDialog(
    title: const Text('New recurring transaction'),
    content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      SegmentedButton<TransactionType>(segments: const [ButtonSegment(value: TransactionType.expense, label: Text('Expense')), ButtonSegment(value: TransactionType.income, label: Text('Income'))], selected: {type}, onSelectionChanged: (v) => setState(() { type = v.first; category = type == TransactionType.income ? 'Income' : 'Bills'; })),
      const SizedBox(height: 10),
      TextField(controller: title, decoration: const InputDecoration(labelText: 'Description')),
      const SizedBox(height: 10),
      TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Amount (' + store.currency + ')')),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(value: category, decoration: const InputDecoration(labelText: 'Category'), items: categories.map((x) => DropdownMenuItem(value: x, child: Text(x))).toList(), onChanged: (x) { if (x != null) setState(() => category = x); }),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(value: accountId, decoration: const InputDecoration(labelText: 'Account'), items: store.activeAccounts.map((a) => DropdownMenuItem(value: a.id, child: Text(a.name))).toList(), onChanged: (x) { if (x != null) setState(() => accountId = x); }),
      const SizedBox(height: 10),
      DropdownButtonFormField<RecurrenceFrequency>(value: frequency, decoration: const InputDecoration(labelText: 'Frequency'), items: RecurrenceFrequency.values.map((x) => DropdownMenuItem(value: x, child: Text(x.name))).toList(), onChanged: (x) { if (x != null) setState(() => frequency = x); }),
      ListTile(contentPadding: EdgeInsets.zero, title: const Text('First due date'), subtitle: Text(DateFormat.yMMMd().format(nextDue)), trailing: const Icon(Icons.calendar_month_outlined), onTap: () async { final picked = await showDatePicker(context: context, initialDate: nextDue, firstDate: DateTime(2000), lastDate: DateTime(2100)); if (picked != null) setState(() => nextDue = picked); }),
    ])),
    actions: [
      TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
      FilledButton(onPressed: () async {
        final value = double.tryParse(amount.text.trim().replaceAll(',', '.'));
        if (title.text.trim().isEmpty || value == null || !value.isFinite || value <= 0) return;
        await store.saveRecurring(MontraRecurring(id: DateTime.now().microsecondsSinceEpoch.toString(), title: title.text.trim(), amount: value, category: category, type: type, accountId: accountId, frequency: frequency, nextDue: nextDue));
        if (dialogContext.mounted) Navigator.pop(dialogContext);
      }, child: const Text('Save schedule')),
    ],
  )));
  title.dispose(); amount.dispose();
}

class TransactionTile extends StatelessWidget {
  const TransactionTile({super.key, required this.store, required this.transaction});
  final MontraStore store;
  final MontraTransaction transaction;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final income = transaction.type == TransactionType.income;
    final tint = income ? const Color(0xFF8BD6AE) : theme.colorScheme.onSurface;
    final icon = switch (transaction.category) {
      'Food' => Icons.restaurant_outlined,
      'Bills' => Icons.receipt_long_outlined,
      'Transport' => Icons.directions_car_outlined,
      'Shopping' => Icons.shopping_bag_outlined,
      'Income' => Icons.south_west_rounded,
      _ => Icons.swap_horiz_rounded,
    };
    return Dismissible(
      key: ValueKey(transaction.id),
      direction: DismissDirection.endToStart,
      background: Container(alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 22), decoration: BoxDecoration(color: const Color(0xFFB75D52), borderRadius: BorderRadius.circular(16)), child: const Icon(Icons.delete_outline_rounded, color: Colors.white)),
      onDismissed: (_) => store.deleteTransaction(transaction.id),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => showEditTransaction(context, store, transaction),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 5),
          child: Row(children: [
          Container(width: 43, height: 43, decoration: BoxDecoration(color: theme.colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(14)), child: Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(transaction.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(transaction.category + ' · ' + DateFormat('MMM d').format(transaction.date), style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ])),
          const SizedBox(width: 8),
          Text((income ? '+' : '−') + money(store, transaction.amount), style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800, color: tint)),
          ]),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(padding: const EdgeInsets.all(36), child: Column(children: [
      Icon(Icons.inbox_outlined, size: 34, color: theme.colorScheme.onSurfaceVariant),
      const SizedBox(height: 10),
      Text(message, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
    ]));
  }
}

Future<void> showAddTransaction(BuildContext context, MontraStore store) async {
  final titleController = TextEditingController();
  final amountController = TextEditingController();
  var type = TransactionType.expense;
  var category = 'Food';
  var accountId = store.activeAccounts.first.id;
  const categories = ['Food', 'Bills', 'Transport', 'Shopping', 'Health', 'Income', 'Other'];
  await showModalBottomSheet<void>(
    context: context, isScrollControlled: true, showDragHandle: true,
    builder: (sheetContext) => StatefulBuilder(builder: (context, setSheetState) => Padding(
      padding: EdgeInsets.fromLTRB(22, 8, 22, MediaQuery.of(context).viewInsets.bottom + 24),
      child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text('New transaction', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 18),
        SegmentedButton<TransactionType>(
          segments: const [
            ButtonSegment(value: TransactionType.expense, label: Text('Expense'), icon: Icon(Icons.north_east_rounded)),
            ButtonSegment(value: TransactionType.income, label: Text('Income'), icon: Icon(Icons.south_west_rounded)),
          ],
          selected: {type},
          onSelectionChanged: (value) => setSheetState(() {
            type = value.first;
            category = type == TransactionType.income ? 'Income' : 'Food';
          }),
        ),
        const SizedBox(height: 14),
        TextField(controller: titleController, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Description', hintText: 'e.g. Weekly groceries')),
        const SizedBox(height: 12),
        TextField(controller: amountController, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Amount (' + store.currency + ')')),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: category, decoration: const InputDecoration(labelText: 'Category'),
          items: categories.map((item) => DropdownMenuItem(value: item, child: Text(item))).toList(),
          onChanged: (value) { if (value != null) setSheetState(() => category = value); },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: accountId, decoration: const InputDecoration(labelText: 'Account'),
          items: store.activeAccounts.map((account) => DropdownMenuItem(value: account.id, child: Text(account.name))).toList(),
          onChanged: (value) { if (value != null) setSheetState(() => accountId = value); },
        ),
        const SizedBox(height: 20),
        SizedBox(width: double.infinity, child: FilledButton(
          onPressed: () async {
            final amount = double.tryParse(amountController.text.trim().replaceAll(',', '.'));
            final title = titleController.text.trim();
            if (title.isEmpty || amount == null || amount <= 0) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a description and a valid amount.')));
              return;
            }
            await store.addTransaction(MontraTransaction(
              id: DateTime.now().microsecondsSinceEpoch.toString(),
              title: title, amount: amount,
              category: type == TransactionType.income ? 'Income' : category,
              date: DateTime.now(), type: type, accountId: accountId,
            ));
            if (context.mounted) Navigator.pop(context);
          },
          child: const Padding(padding: EdgeInsets.all(13), child: Text('Save transaction')),
        )),
      ])),
    )),
  );
}

Future<void> showEditTransaction(BuildContext context, MontraStore store, MontraTransaction transaction) async {
  final titleController = TextEditingController(text: transaction.title);
  final amountController = TextEditingController(text: transaction.amount.toString());
  var type = transaction.type;
  var category = transaction.category;
  var accountId = transaction.accountId;
  const categories = ['Food', 'Bills', 'Transport', 'Shopping', 'Health', 'Income', 'Other'];
  await showModalBottomSheet<void>(
    context: context, isScrollControlled: true, showDragHandle: true,
    builder: (sheetContext) => StatefulBuilder(builder: (context, setSheetState) => Padding(
      padding: EdgeInsets.fromLTRB(22, 8, 22, MediaQuery.of(context).viewInsets.bottom + 24),
      child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text('Edit transaction', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 18),
        SegmentedButton<TransactionType>(
          segments: const [
            ButtonSegment(value: TransactionType.expense, label: Text('Expense'), icon: Icon(Icons.north_east_rounded)),
            ButtonSegment(value: TransactionType.income, label: Text('Income'), icon: Icon(Icons.south_west_rounded)),
          ],
          selected: {type},
          onSelectionChanged: (value) => setSheetState(() {
            type = value.first;
            if (type == TransactionType.income) category = 'Income';
            else if (category == 'Income') category = 'Food';
          }),
        ),
        const SizedBox(height: 14),
        TextField(controller: titleController, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Description')),
        const SizedBox(height: 12),
        TextField(controller: amountController, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Amount (${store.currency})')),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: category, decoration: const InputDecoration(labelText: 'Category'),
          items: categories.map((item) => DropdownMenuItem(value: item, child: Text(item))).toList(),
          onChanged: type == TransactionType.income ? null : (value) { if (value != null) setSheetState(() => category = value); },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: accountId, decoration: const InputDecoration(labelText: 'Account'),
          items: store.activeAccounts.map((account) => DropdownMenuItem(value: account.id, child: Text(account.name))).toList(),
          onChanged: (value) { if (value != null) setSheetState(() => accountId = value); },
        ),
        const SizedBox(height: 20),
        SizedBox(width: double.infinity, child: FilledButton(
          onPressed: () async {
            final amount = double.tryParse(amountController.text.trim().replaceAll(',', '.'));
            final title = titleController.text.trim();
            if (title.isEmpty || amount == null || !amount.isFinite || amount <= 0) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a description and a valid amount.')));
              return;
            }
            await store.updateTransaction(MontraTransaction(
              id: transaction.id, title: title, amount: amount,
              category: type == TransactionType.income ? 'Income' : category,
              date: transaction.date, type: type, accountId: accountId,
              recurringId: transaction.recurringId,
            ));
            if (context.mounted) Navigator.pop(context);
          },
          child: const Padding(padding: EdgeInsets.all(13), child: Text('Save changes')),
        )),
      ])),
    )),
  );
  titleController.dispose();
  amountController.dispose();
}

Future<void> showSettings(BuildContext context, MontraStore store) async {
  await showModalBottomSheet<void>(
    context: context, showDragHandle: true,
    builder: (context) => AnimatedBuilder(animation: store, builder: (context, _) => Padding(
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Settings', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 18),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Dark appearance'),
          subtitle: const Text('Use MONTRA in a darker palette'),
          value: store.isDark,
          onChanged: (_) => store.toggleTheme(),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: store.currency,
          decoration: const InputDecoration(labelText: 'Display currency'),
          items: const [
            DropdownMenuItem(value: 'TND', child: Text('TND · Tunisian dinar')),
            DropdownMenuItem(value: 'EUR', child: Text('EUR · Euro')),
            DropdownMenuItem(value: 'USD', child: Text('USD · US dollar')),
            DropdownMenuItem(value: 'GBP', child: Text('GBP · Pound sterling')),
          ],
          onChanged: (value) { if (value != null) store.setCurrency(value); },
        ),
        const SizedBox(height: 6),
        Text('Changing this setting changes the currency label only; MONTRA does not convert amounts using exchange rates.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 18),
        const Text('Local backup'),
        const SizedBox(height: 6),
        Text('Export a copy of your data or restore it from a MONTRA JSON backup. Backup files are not encrypted; keep them private.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: OutlinedButton.icon(
            onPressed: () => _exportBackup(context, store),
            icon: const Icon(Icons.ios_share_rounded), label: const Text('Export'),
          )),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton.icon(
            onPressed: () => _importBackup(context, store),
            icon: const Icon(Icons.file_open_outlined), label: const Text('Restore'),
          )),
        ]),
        const SizedBox(height: 18),
        Text('Records stay in the app’s local storage. MONTRA adds no separate encryption layer and does not connect to your bank; protect your device with a passcode.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ]),
    )),
  );
}

Future<void> _exportBackup(BuildContext context, MontraStore store) async {
  try {
    final directory = await getTemporaryDirectory();
    final stamp = DateFormat('yyyyMMdd-HHmm').format(DateTime.now());
    final file = File('${directory.path}/montra-backup-$stamp.json');
    await file.writeAsString(store.exportBackupJson(), flush: true);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/json')],
      subject: 'MONTRA local backup',
      text: 'MONTRA financial data backup. Keep this file private.',
    );
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not export backup: $error')));
    }
  }
}

Future<void> _importBackup(BuildContext context, MontraStore store) async {
  try {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom, allowedExtensions: ['json'], withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;
    final selected = picked.files.single;
    final bytes = selected.bytes;
    final source = bytes != null
      ? utf8.decode(bytes)
      : selected.path != null
        ? await File(selected.path!).readAsString()
        : throw const FormatException('The selected file could not be read.');
    if (!context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Restore MONTRA backup?'),
        content: const Text('Restoring replaces the current MONTRA data on this device. Export a backup of your current data first if you may need it.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Replace data')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await store.importBackupJson(source);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Backup restored successfully.')));
    }
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not restore backup: $error')));
    }
  }
}
