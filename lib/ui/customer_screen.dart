import 'package:flutter/material.dart';

import '../domain/aging.dart';
import '../domain/credit_check.dart';
import '../domain/dates.dart';
import '../domain/export.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import 'app_scope.dart';
import 'customer_form.dart';
import 'entry_sheet.dart';
import 'reminders_tab.dart';
import 'share.dart';
import 'verdict_panel.dart';

enum _Menu { edit, statement, remind, writeOff, delete }

/// One customer's page: the balance, the answer to "safe to extend?", and
/// every line behind it.
class CustomerScreen extends StatefulWidget {
  const CustomerScreen({required this.customerId, super.key});

  final String customerId;

  @override
  State<CustomerScreen> createState() => _CustomerScreenState();
}

class _CustomerScreenState extends State<CustomerScreen> {
  final TextEditingController _amount = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _say(String message, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), action: action));
  }

  Future<void> _record(Customer customer, EntryKind kind) async {
    final typed = parsePeso(_amount.text);
    final entry = await showEntrySheet(
      context,
      customer: customer,
      kind: kind,
      amount: kind == EntryKind.utang && (typed ?? 0) > 0 ? typed : null,
    );
    if (entry == null || !mounted) return;
    _amount.clear();
    setState(() {});
    _say('${entry.kind.label} of ${formatPeso(entry.amount)} saved.');
  }

  Future<void> _deleteEntry(Entry entry) async {
    final store = BookScope.read(context);
    final ok = await _confirm(
      title: 'Delete this line?',
      body:
          '${entry.kind.label} of ${formatPeso(entry.amount)} on '
          '${formatDay(entry.at)} will be removed and the balance will change.',
      action: 'Delete line',
    );
    if (!ok || !mounted) return;
    await store.deleteEntry(entry.id);
    if (!mounted) return;
    _say(
      'Line deleted.',
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => store.restoreEntry(entry),
      ),
    );
  }

  Future<bool> _confirm({
    required String title,
    required String body,
    required String action,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _onMenu(_Menu choice, Customer customer, int balance) async {
    final store = BookScope.read(context);
    final navigator = Navigator.of(context);
    switch (choice) {
      case _Menu.edit:
        await showCustomerForm(context, existing: customer);
      case _Menu.statement:
        await shareText(
          context,
          statementText(store.book, customer, store.today),
          subject: 'Utang statement',
        );
      case _Menu.remind:
        await showReminderSheet(context, customer);
      case _Menu.writeOff:
        final ok = await _confirm(
          title: 'Write off ${formatPeso(balance)}?',
          body:
              'This records the whole balance as bad debt and puts '
              '${customer.name} on hold. The lines stay on the page and the '
              'amount is counted under "Written off" in Aging.',
          action: 'Write off',
        );
        if (!ok) return;
        await store.writeOffBalance(customer.id, note: 'Bad debt');
        if (mounted) _say('Balance written off. Customer is on hold.');
      case _Menu.delete:
        final ok = await _confirm(
          title: 'Delete ${customer.name}?',
          body:
              'The customer and every line on their page are erased from '
              'this phone. This cannot be undone.',
          action: 'Delete customer',
        );
        if (!ok) return;
        navigator.pop();
        await store.deleteCustomer(customer.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final customer = book.customerById(widget.customerId);
    if (customer == null) {
      // Deleted while this page was closing.
      return const Scaffold(body: SizedBox.shrink());
    }
    final theme = Theme.of(context);
    final today = store.today;
    final amount = parsePeso(_amount.text) ?? 0;
    final check = safeToExtend(book, customer, amount, today);
    final standing = standingOf(book, customer);
    final flag = limitFlag(
      check.balance,
      check.limit,
      book.settings.nearLimitPercent,
    );
    final room = check.room;
    final lines = book.entriesFor(customer.id);
    final running = <int>[];
    var sum = 0;
    for (final e in lines) {
      sum += e.signed;
      running.add(sum);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(customer.name),
        actions: <Widget>[
          PopupMenuButton<_Menu>(
            tooltip: 'More',
            onSelected: (choice) => _onMenu(choice, customer, check.balance),
            itemBuilder: (_) => <PopupMenuEntry<_Menu>>[
              const PopupMenuItem<_Menu>(
                value: _Menu.edit,
                child: Text('Edit customer'),
              ),
              const PopupMenuItem<_Menu>(
                value: _Menu.statement,
                child: Text('Share statement'),
              ),
              if (check.balance > 0) ...<PopupMenuEntry<_Menu>>[
                const PopupMenuItem<_Menu>(
                  value: _Menu.remind,
                  child: Text('Write a reminder'),
                ),
                const PopupMenuItem<_Menu>(
                  value: _Menu.writeOff,
                  child: Text('Write off balance'),
                ),
              ],
              const PopupMenuItem<_Menu>(
                value: _Menu.delete,
                child: Text('Delete customer'),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: <Widget>[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      check.balance < 0 ? 'Paid ahead' : 'Utang balance',
                      style: theme.textTheme.bodyMedium,
                    ),
                    Text(
                      formatPeso(check.balance.abs()),
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      check.limit > 0
                          ? 'Limit ${formatPeso(check.limit)} · '
                                'Room ${formatPeso(room!)} · ${flag.label}'
                          : 'No credit limit set',
                    ),
                    if (standing.oldestDate != null)
                      Text(
                        'Oldest unpaid: ${formatDay(standing.oldestDate!)} '
                        '(${check.oldestDays} '
                        '${check.oldestDays == 1 ? 'day' : 'days'})',
                      ),
                    if (standing.writtenOff > 0)
                      Text('Written off: ${formatPeso(standing.writtenOff)}'),
                    if (customer.phone.isNotEmpty)
                      Text('Mobile: ${customer.phone}'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('Safe to extend?', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: theme.textTheme.titleLarge,
              decoration: const InputDecoration(
                labelText: 'New utang amount',
                prefixText: '₱ ',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            VerdictPanel(check: check),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton(
                    onPressed: () => _record(customer, EntryKind.utang),
                    child: const Text('Record utang'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _record(customer, EntryKind.bayad),
                    child: const Text('Record bayad'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text('Lines', style: theme.textTheme.titleLarge),
            if (lines.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('Nothing recorded yet.'),
              ),
            // Newest first: the line just written is the one being checked.
            for (var i = lines.length - 1; i >= 0; i--)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${lines[i].kind.label} '
                  '${lines[i].kind == EntryKind.utang ? '+' : '-'}'
                  '${formatPeso(lines[i].amount)}',
                  style: theme.textTheme.titleMedium,
                ),
                subtitle: Text(
                  '${formatDay(lines[i].at)}'
                  '${lines[i].note.isEmpty ? '' : ' · ${lines[i].note}'}\n'
                  'Balance ${formatPeso(running[i])}',
                ),
                isThreeLine: true,
                trailing: IconButton(
                  tooltip: 'Delete line',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _deleteEntry(lines[i]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
