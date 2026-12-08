import 'package:flutter/material.dart';

import '../domain/aging.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import '../domain/reminder.dart';
import 'app_scope.dart';
import 'share.dart';

/// Who to remind today, and the message to send them.
class RemindersTab extends StatelessWidget {
  const RemindersTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final settings = store.book.settings;
    final items = reminderList(store.book, store.today);
    final theme = Theme.of(context);
    final due = <ReminderItem>[
      for (final i in items)
        if (i.due) i,
    ];
    final rest = <ReminderItem>[
      for (final i in items)
        if (!i.due) i,
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[
        if (normalizePhMobile(settings.gcashNumber) == null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.info_outline),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Add your GCash number in Settings and reminders will '
                      'tell customers where to pay.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        Text('Remind today (${due.length})', style: theme.textTheme.titleLarge),
        if (due.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Nobody is past your ${settings.termsDays}-day terms and '
              'waiting for a reminder.',
            ),
          ),
        for (final item in due) _ReminderTile(item: item),
        if (rest.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          Text('Others who owe', style: theme.textTheme.titleLarge),
          for (final item in rest) _ReminderTile(item: item),
        ],
      ],
    );
  }
}

class _ReminderTile extends StatelessWidget {
  const _ReminderTile({required this.item});

  final ReminderItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final since = item.daysSinceReminded;
    final reminded = since == null
        ? 'never reminded'
        : since == 0
        ? 'reminded today'
        : 'reminded $since ${since == 1 ? 'day' : 'days'} ago';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(item.customer.name, style: theme.textTheme.titleMedium),
      subtitle: Text(
        'Oldest unpaid: ${item.oldestDays} '
        '${item.oldestDays == 1 ? 'day' : 'days'}'
        '${item.overdue ? '' : ' (within terms)'} · $reminded',
      ),
      trailing: Text(
        formatPeso(item.balance),
        style: theme.textTheme.titleMedium,
      ),
      onTap: () => showReminderSheet(context, item.customer),
    );
  }
}

/// Opens the collect-request message for [customer], ready to copy or share.
Future<void> showReminderSheet(BuildContext context, Customer customer) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _ReminderSheet(customerId: customer.id),
  );
}

class _ReminderSheet extends StatefulWidget {
  const _ReminderSheet({required this.customerId});

  final String customerId;

  @override
  State<_ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends State<_ReminderSheet> {
  final TextEditingController _message = TextEditingController();
  ReminderLanguage _language = ReminderLanguage.tagalog;
  bool _written = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  /// Writes the message for the chosen language into the box. Anything the
  /// owner typed over the last one is replaced: picking a language means
  /// "write it again".
  void _write() {
    final store = BookScope.read(context);
    final customer = store.book.customerById(widget.customerId);
    if (customer == null) return;
    final standing = standingOf(store.book, customer);
    _message.text =
        collectRequestText(
          customer: customer,
          balance: standing.balance,
          settings: store.book.settings,
          language: _language,
          oldestDate: standing.oldestDate,
        ) ??
        '';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_written) {
      _written = true;
      _write();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final theme = Theme.of(context);
    final customer = store.book.customerById(widget.customerId);
    if (customer == null) return const SizedBox.shrink();
    final balance = store.book.balanceOf(customer.id);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Reminder for ${customer.name}',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              balance > 0
                  ? 'Owes ${formatPeso(balance)}'
                  : 'Owes nothing — there is no reminder to send.',
            ),
            if (balance > 0) ...<Widget>[
              const SizedBox(height: 12),
              SegmentedButton<ReminderLanguage>(
                segments: <ButtonSegment<ReminderLanguage>>[
                  for (final language in ReminderLanguage.values)
                    ButtonSegment<ReminderLanguage>(
                      value: language,
                      label: Text(language.label),
                    ),
                ],
                selected: <ReminderLanguage>{_language},
                showSelectedIcon: false,
                onSelectionChanged: (picked) => setState(() {
                  _language = picked.first;
                  _write();
                }),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _message,
                minLines: 4,
                maxLines: 9,
                decoration: const InputDecoration(
                  labelText: 'Message (you can edit it)',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Send it privately to the customer from your own chat or SMS '
                'app. This app sends nothing and does not connect to GCash. '
                'If you also use the request feature inside your GCash app, '
                'enter the same amount there.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => copyText(context, _message.text),
                      icon: const Icon(Icons.copy),
                      label: const Text('Copy'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => shareText(
                        context,
                        _message.text,
                        subject: 'Utang reminder',
                      ),
                      icon: const Icon(Icons.ios_share),
                      label: const Text('Share'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  final navigator = Navigator.of(context);
                  await store.markReminded(customer.id);
                  navigator.pop();
                },
                child: const Text('Mark as reminded today'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
