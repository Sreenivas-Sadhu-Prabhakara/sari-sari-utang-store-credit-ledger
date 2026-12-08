import 'package:flutter_test/flutter_test.dart';
import 'package:utang_ledger/domain/aging.dart';
import 'package:utang_ledger/domain/export.dart';
import 'package:utang_ledger/domain/ledger.dart';

import 'fixtures.dart';

void main() {
  group('csvField', () {
    test('quotes commas, quotes and line breaks', () {
      expect(csvField('bigas'), 'bigas');
      expect(csvField('bigas, sardinas'), '"bigas, sardinas"');
      expect(csvField('3 "big" cans'), '"3 ""big"" cans"');
      expect(csvField('a\nb'), '"a\nb"');
    });

    test('text a spreadsheet would run as a formula is defused', () {
      expect(
        csvField('=HYPERLINK("http://x")'),
        '"\'=HYPERLINK(""http://x"")"',
      );
      expect(csvField('+63917'), "'+63917");
      expect(csvField('-5'), "'-5");
      expect(csvField('@cmd'), "'@cmd");
      expect(csvField(''), '');
    });
  });

  final book = bookOf(
    <Customer>[nena.copyWith(phone: '+63 917 123 4567'), boyet],
    <Entry>[
      utang(boyet, 40, 2),
      utang(nena, 150, 20, note: 'bigas, sardinas'),
      bayad(nena, 100, 5),
      writeOff(nena, 20, 1),
    ],
    settings: const Settings(storeName: 'Tindahan ni Nanay'),
  );

  test('CSV has every line, oldest first, with signed amounts', () {
    expect(
      exportCsv(book),
      'date,customer,phone,type,amount_php,signed_php,note\n'
      '2026-11-18,Aling Nena,\'+63 917 123 4567,utang,150.00,150.00,'
      '"bigas, sardinas"\n'
      '2026-12-03,Aling Nena,\'+63 917 123 4567,bayad,100.00,-100.00,\n'
      '2026-12-06,Boyet,,utang,40.00,40.00,\n'
      '2026-12-07,Aling Nena,\'+63 917 123 4567,write_off,20.00,-20.00,\n',
    );
  });

  test('an empty book exports just the header', () {
    expect(
      exportCsv(Book.empty),
      'date,customer,phone,type,amount_php,signed_php,note\n',
    );
  });

  test('statement shows every line with a running balance', () {
    expect(
      statementText(book, book.customers.first, today),
      'Tindahan ni Nanay — utang statement\n'
      'Customer: Aling Nena\n'
      'Mobile: +63 917 123 4567\n'
      'As of: 8 Dec 2026\n'
      '\n'
      '2026-11-18  Utang  +₱150.00  balance ₱150.00  (bigas, sardinas)\n'
      '2026-12-03  Bayad  -₱100.00  balance ₱50.00\n'
      '2026-12-07  Written off  -₱20.00  balance ₱30.00\n'
      '\n'
      'Balance owed: ₱30.00\n'
      'Oldest unpaid utang: 18 Nov 2026 (20 days)\n'
      'Written off: ₱20.00\n',
    );
  });

  test('statement for a settled and for a paid-ahead customer', () {
    final settled = bookOf(
      <Customer>[nena],
      <Entry>[utang(nena, 10, 3), bayad(nena, 10, 1)],
    );
    expect(
      statementText(settled, nena, today),
      contains('Balance: settled, nothing owed.'),
    );
    final ahead = settled.withEntry(bayad(nena, 25, 0));
    expect(
      statementText(ahead, nena, today),
      contains('Paid ahead: the store holds ₱25.00.'),
    );
    expect(
      statementText(bookOf(<Customer>[nena], const <Entry>[]), nena, today),
      contains('No lines recorded.'),
    );
  });

  test('aging summary', () {
    expect(
      agingText(agingReport(book, today), book.settings),
      'Tindahan ni Nanay — utang aging as of 8 Dec 2026\n'
      'Total receivable: ₱70.00\n'
      '  0–7 days: ₱40.00\n'
      '  8–15 days: ₱0.00\n'
      '  16–30 days: ₱30.00\n'
      '  31–60 days: ₱0.00\n'
      '  61+ days: ₱0.00\n'
      'Overdue (older than 15 days): ₱30.00\n'
      'Written off to date: ₱20.00\n'
      '\n'
      'Aling Nena: ₱30.00, oldest 20 days\n'
      'Boyet: ₱40.00, oldest 2 days\n',
    );
  });
}
