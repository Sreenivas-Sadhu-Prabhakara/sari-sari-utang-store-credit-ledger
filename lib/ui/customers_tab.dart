import 'package:flutter/material.dart';

import '../domain/aging.dart';
import '../domain/credit_check.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import 'app_scope.dart';
import 'customer_screen.dart';
import 'theme.dart';

/// The counter list: everyone with a page, the riskiest first, each with the
/// answer to "safe to extend?" visible before the page is even opened.
class CustomersTab extends StatefulWidget {
  const CustomersTab({super.key});

  @override
  State<CustomersTab> createState() => _CustomersTabState();
}

class _CustomersTabState extends State<CustomersTab> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final today = store.today;
    final theme = Theme.of(context);

    if (book.customers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.menu_book_outlined,
                size: 56,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text('The listahan is empty', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              const Text(
                'Add the first customer who buys on utang. You can set a '
                'credit limit for each one, or one limit for everybody in '
                'Settings.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final report = agingReport(book, today);
    final checks = <(Customer, CreditCheck)>[
      for (final c in book.customers) (c, safeToExtend(book, c, 0, today)),
    ];
    final overLimit = checks
        .where(
          (p) =>
              limitFlag(
                p.$2.balance,
                p.$2.limit,
                book.settings.nearLimitPercent,
              ) ==
              LimitFlag.over,
        )
        .length;
    checks.sort((a, b) {
      final bySeverity = b.$2.verdict.index.compareTo(a.$2.verdict.index);
      if (bySeverity != 0) return bySeverity;
      final byBalance = b.$2.balance.compareTo(a.$2.balance);
      return byBalance != 0
          ? byBalance
          : nameKey(a.$1.name).compareTo(nameKey(b.$1.name));
    });
    final key = nameKey(_query);
    final shown = <(Customer, CreditCheck)>[
      for (final p in checks)
        if (key.isEmpty || nameKey(p.$1.name).contains(key)) p,
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Total utang out', style: theme.textTheme.bodyMedium),
                Text(
                  formatPeso(report.receivable),
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: <Widget>[
                    Text('${report.rows.length} owing'),
                    Text('Overdue ${formatPeso(report.overdue)}'),
                    Text('$overLimit over limit'),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          decoration: const InputDecoration(
            labelText: 'Find a customer',
            prefixIcon: Icon(Icons.search),
          ),
          textInputAction: TextInputAction.search,
          onChanged: (value) => setState(() => _query = value),
        ),
        const SizedBox(height: 8),
        if (shown.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('No customer with that name.'),
          ),
        for (final (customer, check) in shown)
          _CustomerTile(customer: customer, check: check),
      ],
    );
  }
}

class _CustomerTile extends StatelessWidget {
  const _CustomerTile({required this.customer, required this.check});

  final Customer customer;
  final CreditCheck check;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = AppTheme.verdictInk(check.verdict, theme.brightness);
    final oldest = check.oldestDays;
    final detail = customer.onHold
        ? 'On hold'
        : check.balance < 0
        ? 'Paid ahead'
        : oldest == null
        ? 'Nothing owed'
        : 'Oldest unpaid: $oldest ${oldest == 1 ? 'day' : 'days'}';

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(AppTheme.verdictIcon(check.verdict), color: ink, size: 30),
      title: Text(customer.name, style: theme.textTheme.titleMedium),
      subtitle: Text(detail),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Text(formatPeso(check.balance), style: theme.textTheme.titleMedium),
          Text(
            AppTheme.verdictWord(check.verdict),
            style: theme.textTheme.labelLarge?.copyWith(
              color: ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CustomerScreen(customerId: customer.id),
        ),
      ),
    );
  }
}
