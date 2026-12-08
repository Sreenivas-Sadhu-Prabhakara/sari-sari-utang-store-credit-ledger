import 'package:flutter/material.dart';

import '../domain/credit_check.dart';
import '../domain/dates.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import 'app_scope.dart';
import 'verdict_panel.dart';

/// Opens the sheet that writes one utang or bayad line for [customer].
/// Returns the line that was saved, or null.
Future<Entry?> showEntrySheet(
  BuildContext context, {
  required Customer customer,
  required EntryKind kind,
  int? amount,
}) {
  return showModalBottomSheet<Entry>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _EntrySheet(customer: customer, kind: kind, amount: amount),
  );
}

class _EntrySheet extends StatefulWidget {
  const _EntrySheet({required this.customer, required this.kind, this.amount});

  final Customer customer;
  final EntryKind kind;
  final int? amount;

  @override
  State<_EntrySheet> createState() => _EntrySheetState();
}

class _EntrySheetState extends State<_EntrySheet> {
  late final TextEditingController _amount = TextEditingController(
    text: (widget.amount ?? 0) > 0 ? centavosToDecimal(widget.amount!) : '',
  );
  final TextEditingController _note = TextEditingController();

  /// Null means today. An old notebook line keeps its original date, which is
  /// what makes the aging true from the first day.
  DateTime? _date;
  String? _amountError;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  bool get _isUtang => widget.kind == EntryKind.utang;

  Future<void> _pickDate() async {
    final today = BookScope.read(context).today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? today,
      firstDate: DateTime(today.year - 5),
      lastDate: today,
      helpText: _isUtang ? 'Day the goods were taken' : 'Day it was paid',
    );
    if (picked == null) return;
    // Keep the wall-clock time for today so same-day lines stay in order.
    setState(
      () => _date = dayNumber(picked) == dayNumber(today) ? null : picked,
    );
  }

  Future<void> _save() async {
    final store = BookScope.read(context);
    final navigator = Navigator.of(context);
    final amount = parsePeso(_amount.text);
    if (amount == null || amount <= 0) {
      setState(() => _amountError = 'Enter pesos like 120 or 120.50');
      return;
    }
    final entry = await store.addEntry(
      customerId: widget.customer.id,
      kind: widget.kind,
      amount: amount,
      at: _date,
      note: _note.text,
    );
    if (entry == null) {
      setState(() => _amountError = 'That line could not be saved');
      return;
    }
    navigator.pop(entry);
  }

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final theme = Theme.of(context);
    final amount = parsePeso(_amount.text) ?? 0;
    final customer =
        store.book.customerById(widget.customer.id) ?? widget.customer;
    final check = _isUtang
        ? safeToExtend(store.book, customer, amount, store.today)
        : null;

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
              _isUtang
                  ? 'Utang for ${customer.name}'
                  : 'Bayad from ${customer.name}',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amount,
              autofocus: widget.amount == null,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: theme.textTheme.titleLarge,
              decoration: InputDecoration(
                labelText: 'Amount in pesos',
                prefixText: '₱ ',
                errorText: _amountError,
              ),
              onChanged: (_) => setState(() => _amountError = null),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: _isUtang
                    ? 'Goods taken (optional)'
                    : 'Note, e.g. GCash reference (optional)',
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.event),
                label: Text(
                  _date == null ? 'Date: today' : 'Date: ${formatDay(_date!)}',
                ),
              ),
            ),
            if (check != null && check.verdict != Verdict.yes) ...<Widget>[
              const SizedBox(height: 4),
              VerdictPanel(check: check),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _save,
              child: Text(
                !_isUtang
                    ? 'Save bayad'
                    : check!.verdict == Verdict.no
                    ? 'Save utang anyway'
                    : 'Save utang',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
