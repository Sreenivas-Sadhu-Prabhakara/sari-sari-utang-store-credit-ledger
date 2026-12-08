import 'package:flutter/material.dart';

import '../domain/ledger.dart';
import '../domain/money.dart';
import '../domain/reminder.dart';
import 'app_scope.dart';

/// Opens the add-customer sheet, or the edit sheet when [existing] is given.
/// Returns the saved customer, or null if the sheet was dismissed.
Future<Customer?> showCustomerForm(BuildContext context, {Customer? existing}) {
  return showModalBottomSheet<Customer>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _CustomerForm(existing: existing),
  );
}

class _CustomerForm extends StatefulWidget {
  const _CustomerForm({this.existing});

  final Customer? existing;

  @override
  State<_CustomerForm> createState() => _CustomerFormState();
}

class _CustomerFormState extends State<_CustomerForm> {
  late final TextEditingController _name = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final TextEditingController _phone = TextEditingController(
    text: widget.existing?.phone ?? '',
  );
  late final TextEditingController _limit = TextEditingController(
    text: (widget.existing?.limit ?? 0) > 0
        ? centavosToDecimal(widget.existing!.limit)
        : '',
  );
  late bool _onHold = widget.existing?.onHold ?? false;

  String? _nameError;
  String? _phoneError;
  String? _limitError;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _limit.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final store = BookScope.read(context);
    final navigator = Navigator.of(context);
    final existing = widget.existing;
    final name = _name.text.trim();
    final phone = _phone.text.trim();
    final limitText = _limit.text.trim();
    final limit = limitText.isEmpty ? 0 : parsePeso(limitText);
    final sameName = store.book.customerByName(name);

    setState(() {
      _nameError = name.isEmpty
          ? 'Enter a name'
          : sameName != null && sameName.id != existing?.id
          ? '${sameName.name} already has a page'
          : null;
      _phoneError = phone.isNotEmpty && normalizePhMobile(phone) == null
          ? 'Use an 11-digit mobile like 0917 123 4567, or leave blank'
          : null;
      _limitError = limit == null
          ? 'Enter pesos like 500 or 500.00, or leave blank'
          : null;
    });
    if (_nameError != null || _phoneError != null || limit == null) return;

    Customer? saved;
    if (existing == null) {
      saved = await store.addCustomer(name: name, phone: phone, limit: limit);
    } else {
      final next = Customer(
        id: existing.id,
        name: name,
        phone: phone,
        limit: limit,
        onHold: _onHold,
        lastRemindedAt: existing.lastRemindedAt,
      );
      if (await store.updateCustomer(next)) saved = next;
    }
    if (saved != null) navigator.pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final defaultLimit = BookScope.of(context).book.settings.defaultLimit;
    final editing = widget.existing != null;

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
              editing ? 'Edit customer' : 'New customer',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              autofocus: !editing,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Name',
                errorText: _nameError,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'Mobile number (optional)',
                errorText: _phoneError,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _limit,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Credit limit in pesos (optional)',
                helperText: defaultLimit > 0
                    ? 'Blank = store limit of ${formatPeso(defaultLimit)}'
                    : 'Blank = no limit (no store limit is set)',
                errorText: _limitError,
              ),
            ),
            if (editing)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('On hold'),
                subtitle: const Text('No new utang until you switch this off'),
                value: _onHold,
                onChanged: (value) => setState(() => _onHold = value),
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _save,
              child: Text(editing ? 'Save changes' : 'Save customer'),
            ),
          ],
        ),
      ),
    );
  }
}
