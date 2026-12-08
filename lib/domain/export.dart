/// Text the owner can take out of the phone: the whole book as CSV, one
/// customer's statement, and the aging summary.
///
/// There is no cloud copy of the book, so the CSV is the backup. The
/// statement is also how the store answers a customer who asks to see what is
/// recorded about them.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'aging.dart';
import 'dates.dart';
import 'ledger.dart';
import 'money.dart';

/// Makes one CSV field safe.
///
/// Quotes per RFC 4180, and puts an apostrophe in front of text a spreadsheet
/// would run as a formula (`=`, `+`, `-`, `@`, tab, carriage return) — a
/// customer name or note is typed by hand and must never execute.
String csvField(String value) {
  var field = value;
  if (field.isNotEmpty && '=+-@\t\r'.contains(field[0])) field = "'$field";
  final needsQuotes =
      field.contains(',') ||
      field.contains('"') ||
      field.contains('\n') ||
      field.contains('\r');
  return needsQuotes ? '"${field.replaceAll('"', '""')}"' : field;
}

/// Every line in the book, oldest first.
///
/// `amount_php` is always positive with the direction in `type`;
/// `signed_php` is what sums to a balance.
String exportCsv(Book book) {
  final rows = <String>['date,customer,phone,type,amount_php,signed_php,note'];
  final indexed = <(int, Entry)>[
    for (var i = 0; i < book.entries.length; i++) (i, book.entries[i]),
  ];
  indexed.sort((a, b) {
    final byDate = a.$2.at.compareTo(b.$2.at);
    return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
  });
  for (final (_, e) in indexed) {
    final customer = book.customerById(e.customerId);
    rows.add(
      <String>[
        formatIsoDate(e.at),
        csvField(customer?.name ?? ''),
        csvField(customer?.phone ?? ''),
        e.kind.code,
        centavosToDecimal(e.amount),
        centavosToDecimal(e.signed),
        csvField(e.note),
      ].join(','),
    );
  }
  return '${rows.join('\n')}\n';
}

/// Everything the book holds about one customer, in plain text.
String statementText(Book book, Customer customer, DateTime today) {
  final standing = standingOf(book, customer);
  final store = book.settings.storeName;
  final lines = <String>[
    '${store.isEmpty ? 'Store' : store} — utang statement',
    'Customer: ${customer.name}',
    if (customer.phone.isNotEmpty) 'Mobile: ${customer.phone}',
    'As of: ${formatDay(today)}',
    '',
  ];
  final entries = book.entriesFor(customer.id);
  var running = 0;
  for (final e in entries) {
    running += e.signed;
    final sign = e.kind == EntryKind.utang ? '+' : '-';
    lines.add(
      '${formatIsoDate(e.at)}  ${e.kind.label}  $sign${formatPeso(e.amount)}'
      '  balance ${formatPeso(running)}'
      '${e.note.isEmpty ? '' : '  (${e.note})'}',
    );
  }
  if (entries.isEmpty) lines.add('No lines recorded.');
  lines.add('');
  if (standing.balance > 0) {
    lines.add('Balance owed: ${formatPeso(standing.balance)}');
    lines.add(
      'Oldest unpaid utang: ${formatDay(standing.oldestDate!)} '
      '(${standing.oldestDays(today)} days)',
    );
  } else if (standing.balance == 0) {
    lines.add('Balance: settled, nothing owed.');
  } else {
    lines.add('Paid ahead: the store holds ${formatPeso(standing.advance)}.');
  }
  if (standing.writtenOff > 0) {
    lines.add('Written off: ${formatPeso(standing.writtenOff)}');
  }
  return '${lines.join('\n')}\n';
}

/// The aging report as plain text, one customer per line.
String agingText(AgingReport report, Settings settings) {
  final lines = <String>[
    '${settings.storeName.isEmpty ? 'Store' : settings.storeName}'
        ' — utang aging as of ${formatDay(report.asOf)}',
    'Total receivable: ${formatPeso(report.receivable)}',
    for (var i = 0; i < bucketCount; i++)
      '  ${bucketLabel(i)}: ${formatPeso(report.totals[i])}',
    'Overdue (older than ${settings.termsDays} days): '
        '${formatPeso(report.overdue)}',
    if (report.writtenOff > 0)
      'Written off to date: ${formatPeso(report.writtenOff)}',
    if (report.advances > 0)
      'Paid ahead by customers: ${formatPeso(report.advances)}',
    '',
  ];
  if (report.rows.isEmpty) lines.add('Nobody owes anything.');
  for (final row in report.rows) {
    lines.add(
      '${row.customer.name}: ${formatPeso(row.total)}, '
      'oldest ${row.oldestDays} days',
    );
  }
  return '${lines.join('\n')}\n';
}
