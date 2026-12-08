import 'package:flutter/material.dart';

import '../domain/credit_check.dart';
import '../domain/money.dart';
import 'theme.dart';

/// The answer to "safe to extend?": a word, an icon, a colour, and every
/// reason behind it. Never colour alone.
class VerdictPanel extends StatelessWidget {
  const VerdictPanel({required this.check, super.key});

  final CreditCheck check;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final ink = AppTheme.verdictInk(check.verdict, brightness);
    final word = AppTheme.verdictWord(check.verdict);
    final limit = check.limit > 0 ? formatPeso(check.limit) : 'not set';

    return Semantics(
      container: true,
      label: 'Safe to extend: $word',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.verdictFill(check.verdict, brightness),
          borderRadius: const BorderRadius.all(Radius.circular(12)),
          border: Border.all(color: ink, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(AppTheme.verdictIcon(check.verdict), color: ink, size: 34),
                const SizedBox(width: 10),
                Text(
                  word,
                  style: theme.textTheme.headlineMedium?.copyWith(color: ink),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (check.reasons.isEmpty)
              Text(
                check.amount > 0
                    ? 'Within the limit and nothing overdue.'
                    : 'Within the limit and nothing overdue. '
                          'Type an amount to check a sale.',
              ),
            for (final reason in check.reasons)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(reason.message),
              ),
            const SizedBox(height: 8),
            Text(
              check.amount > 0
                  ? 'Balance after this sale: '
                        '${formatPeso(check.balanceAfter)} · Limit: $limit'
                  : 'Balance: ${formatPeso(check.balance)} · Limit: $limit',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
