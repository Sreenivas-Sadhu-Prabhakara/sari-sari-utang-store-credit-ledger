import 'package:flutter/material.dart';

import '../domain/aging.dart';
import '../domain/export.dart';
import '../domain/money.dart';
import 'app_scope.dart';
import 'customer_screen.dart';
import 'share.dart';

/// Receivables aging: how much is owed, and how old it is.
class AgingTab extends StatelessWidget {
  const AgingTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final settings = store.book.settings;
    final report = agingReport(store.book, store.today);
    final theme = Theme.of(context);
    final total = report.receivable;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Total receivable', style: theme.textTheme.bodyMedium),
                Text(formatPeso(total), style: theme.textTheme.headlineMedium),
                const SizedBox(height: 12),
                for (var i = 0; i < bucketCount; i++)
                  _BucketRow(
                    label: bucketLabel(i),
                    amount: report.totals[i],
                    total: total,
                  ),
                const Divider(height: 24),
                Text(
                  'Overdue (older than ${settings.termsDays} days): '
                  '${formatPeso(report.overdue)}',
                ),
                Text(
                  'Past your stop line (${settings.stopDays} days): '
                  '${formatPeso(report.pastStop)}',
                ),
                Text('Written off to date: ${formatPeso(report.writtenOff)}'),
                if (report.advances > 0)
                  Text(
                    'Paid ahead by customers: ${formatPeso(report.advances)}',
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Payments settle the oldest utang first. Age is counted from the '
          'day the goods were taken.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        if (report.rows.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text('Nobody owes anything.'),
          ),
        for (final row in report.rows)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(row.customer.name, style: theme.textTheme.titleMedium),
            subtitle: Text(
              <String>[
                for (var i = 0; i < bucketCount; i++)
                  if (row.buckets[i] > 0)
                    '${bucketLabel(i)}: ${formatPeso(row.buckets[i])}',
              ].join('\n'),
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(formatPeso(row.total), style: theme.textTheme.titleMedium),
                Text('oldest ${row.oldestDays} d'),
              ],
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CustomerScreen(customerId: row.customer.id),
              ),
            ),
          ),
        if (report.rows.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => shareText(
              context,
              agingText(report, settings),
              subject: 'Utang aging',
            ),
            icon: const Icon(Icons.ios_share),
            label: const Text('Share aging summary'),
          ),
        ],
      ],
    );
  }
}

class _BucketRow extends StatelessWidget {
  const _BucketRow({
    required this.label,
    required this.amount,
    required this.total,
  });

  final String label;
  final int amount;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text(label)),
              Text(formatPeso(amount)),
            ],
          ),
          const SizedBox(height: 4),
          // A bar is a picture, not arithmetic: the ratio is only ever drawn.
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : amount / total,
              minHeight: 6,
              borderRadius: const BorderRadius.all(Radius.circular(3)),
            ),
          ),
        ],
      ),
    );
  }
}
