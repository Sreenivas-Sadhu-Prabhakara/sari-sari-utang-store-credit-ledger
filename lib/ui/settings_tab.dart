import 'package:flutter/material.dart';

import '../domain/export.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import '../domain/reminder.dart';
import 'app_scope.dart';
import 'share.dart';

/// The store's own details and credit policy, the backup, and the privacy
/// controls. Every threshold the "safe to extend?" answer uses is set here.
class SettingsTab extends StatefulWidget {
  const SettingsTab({super.key});

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  final TextEditingController _store = TextEditingController();
  final TextEditingController _gcash = TextEditingController();
  final TextEditingController _gcashName = TextEditingController();
  final TextEditingController _limit = TextEditingController();
  final TextEditingController _terms = TextEditingController();
  final TextEditingController _stop = TextEditingController();
  final TextEditingController _near = TextEditingController();
  final TextEditingController _gap = TextEditingController();
  final Map<String, String> _errors = <String, String>{};
  bool _loaded = false;

  void _fill(Settings s) {
    _store.text = s.storeName;
    _gcash.text = s.gcashNumber;
    _gcashName.text = s.gcashName;
    _limit.text = s.defaultLimit > 0 ? centavosToDecimal(s.defaultLimit) : '';
    _terms.text = '${s.termsDays}';
    _stop.text = '${s.stopDays}';
    _near.text = '${s.nearLimitPercent}';
    _gap.text = '${s.reminderGapDays}';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      _fill(BookScope.read(context).book.settings);
    }
  }

  @override
  void dispose() {
    for (final c in <TextEditingController>[
      _store,
      _gcash,
      _gcashName,
      _limit,
      _terms,
      _stop,
      _near,
      _gap,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// A whole number between [min] and [max], or null with an error noted.
  int? _whole(String key, TextEditingController c, int min, int max) {
    final value = int.tryParse(c.text.trim());
    if (value == null || value < min || value > max) {
      _errors[key] = 'Enter a whole number from $min to $max';
      return null;
    }
    return value;
  }

  Future<void> _save() async {
    final store = BookScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    _errors.clear();

    final gcashText = _gcash.text.trim();
    final gcash = gcashText.isEmpty ? '' : normalizePhMobile(gcashText);
    if (gcash == null) {
      _errors['gcash'] = 'Use an 11-digit mobile like 0917 123 4567';
    }
    final limitText = _limit.text.trim();
    final limit = limitText.isEmpty ? 0 : parsePeso(limitText);
    if (limit == null) {
      _errors['limit'] = 'Enter pesos like 500, or leave blank';
    }
    final terms = _whole('terms', _terms, 1, 365);
    final stop = _whole('stop', _stop, 1, 730);
    final near = _whole('near', _near, 1, 100);
    final gap = _whole('gap', _gap, 1, 90);
    if (terms != null && stop != null && stop < terms) {
      _errors['stop'] = 'Must be at least the $terms days above';
    }
    setState(() {});
    if (_errors.isNotEmpty) return;

    final next = Settings(
      storeName: _store.text,
      gcashNumber: gcash!,
      gcashName: _gcashName.text,
      defaultLimit: limit!,
      termsDays: terms!,
      stopDays: stop!,
      nearLimitPercent: near!,
      reminderGapDays: gap!,
    ).normalized();
    await store.updateSettings(next);
    _fill(next);
    messenger.showSnackBar(const SnackBar(content: Text('Settings saved.')));
  }

  Future<void> _wipe() async {
    final store = BookScope.read(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete everything?'),
        content: const Text(
          'Every customer, every line and your settings on this phone will '
          'be erased. There is no other copy unless you exported one.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete everything'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await store.deleteEverything();
    if (mounted) setState(() => _fill(store.book.settings));
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    String? errorKey,
    String? helper,
    TextInputType? keyboard,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      keyboardType: keyboard,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 3,
        errorText: errorKey == null ? null : _errors[errorKey],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final theme = Theme.of(context);
    const number = TextInputType.number;
    const money = TextInputType.numberWithOptions(decimal: true);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[
        Text('Your store', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        _field(_store, 'Store name'),
        _field(
          _gcash,
          'Your GCash number',
          errorKey: 'gcash',
          keyboard: TextInputType.phone,
          helper: 'Printed in reminders so customers know where to pay.',
        ),
        _field(
          _gcashName,
          'Name shown on your GCash account',
          helper: 'Lets the customer check they are paying the right person.',
        ),
        const SizedBox(height: 8),
        Text('Your credit rules', style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          'These are your own rules for your own counter, not legal limits. '
          'Change them to match how you run the store.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        _field(
          _limit,
          'Store credit limit per customer, in pesos',
          errorKey: 'limit',
          keyboard: money,
          helper: 'Used for anyone without a limit of their own. Blank = none.',
        ),
        _field(
          _terms,
          'Terms: utang is overdue after this many days',
          errorKey: 'terms',
          keyboard: number,
          helper: 'Past this, the answer becomes CAREFUL.',
        ),
        _field(
          _stop,
          'Stop line: no new utang after this many days',
          errorKey: 'stop',
          keyboard: number,
          helper: 'Past this, the answer becomes NO.',
        ),
        _field(
          _near,
          'Warn when the balance reaches this % of the limit',
          errorKey: 'near',
          keyboard: number,
        ),
        _field(
          _gap,
          'Days to wait before reminding the same customer again',
          errorKey: 'gap',
          keyboard: number,
        ),
        FilledButton(onPressed: _save, child: const Text('Save settings')),
        const SizedBox(height: 24),
        Text('Backup', style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        const Text(
          'The book exists only on this phone. Export it now and then and '
          'keep the file somewhere safe.',
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => shareText(
            context,
            exportCsv(store.book),
            subject: 'Utang ledger export',
          ),
          icon: const Icon(Icons.ios_share),
          label: const Text('Share all lines as CSV'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => copyText(context, exportCsv(store.book)),
          icon: const Icon(Icons.copy),
          label: const Text('Copy all lines as CSV'),
        ),
        const SizedBox(height: 24),
        Text('Privacy', style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        const Text(
          'Names, mobile numbers and what each person owes are personal '
          'information under the Data Privacy Act of 2012 (Republic Act No. '
          '10173). This app keeps them on this phone only and sends them '
          'nowhere.\n\n'
          'Keep the phone locked. Record only what you need to collect. If a '
          'customer asks, show them their own page (Share statement), fix '
          'what is wrong, and delete their page when it is no longer needed. '
          'Send reminders to the customer only — never post a list of who '
          'owes.',
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _wipe,
          style: OutlinedButton.styleFrom(
            foregroundColor: theme.colorScheme.error,
          ),
          icon: const Icon(Icons.delete_forever_outlined),
          label: const Text('Delete all data on this phone'),
        ),
      ],
    );
  }
}
