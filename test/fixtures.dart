import 'package:utang_ledger/domain/ledger.dart';

/// The day every test treats as "today": Tuesday 8 December 2026.
final DateTime today = DateTime(2026, 12, 8, 10);

/// [n] days before [today], mid-morning.
DateTime daysAgo(int n) => DateTime(2026, 12, 8 - n, 9, 30);

const Customer nena = Customer(id: 'c1', name: 'Aling Nena');
const Customer boyet = Customer(id: 'c2', name: 'Boyet', limit: 20000);

var _seq = 0;

Entry utang(Customer c, int pesos, int ago, {String note = ''}) => Entry(
  id: 'e${_seq++}',
  customerId: c.id,
  kind: EntryKind.utang,
  amount: pesos * 100,
  at: daysAgo(ago),
  note: note,
);

Entry bayad(Customer c, int pesos, int ago) => Entry(
  id: 'e${_seq++}',
  customerId: c.id,
  kind: EntryKind.bayad,
  amount: pesos * 100,
  at: daysAgo(ago),
);

Entry writeOff(Customer c, int pesos, int ago) => Entry(
  id: 'e${_seq++}',
  customerId: c.id,
  kind: EntryKind.writeOff,
  amount: pesos * 100,
  at: daysAgo(ago),
);

Book bookOf(
  List<Customer> customers,
  List<Entry> entries, {
  Settings settings = const Settings(),
}) => Book(settings: settings, customers: customers, entries: entries);
