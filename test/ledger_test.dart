import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:utang_ledger/domain/ledger.dart';

import 'fixtures.dart';

void main() {
  test('balance is utang minus bayad minus write-offs', () {
    final book = bookOf(
      <Customer>[nena, boyet],
      <Entry>[
        utang(nena, 150, 20),
        utang(nena, 80, 10),
        bayad(nena, 100, 5),
        writeOff(nena, 30, 1),
        utang(boyet, 40, 2),
      ],
    );
    expect(book.balanceOf(nena.id), 10000);
    expect(book.balanceOf(boyet.id), 4000);
    expect(book.balanceOf('nobody'), 0);
  });

  test('entriesFor is in date order even when a line is entered late', () {
    final late = utang(nena, 10, 30, note: 'from the old notebook');
    final book = bookOf(
      <Customer>[nena],
      <Entry>[utang(nena, 20, 3), bayad(nena, 5, 1), late],
    );
    expect(book.entriesFor(nena.id).first.id, late.id);
    expect(book.entriesFor(nena.id).map((e) => e.amount), <int>[
      1000,
      2000,
      500,
    ]);
  });

  test('lines at the same instant keep the order they were written in', () {
    final at = daysAgo(2);
    Entry e(String id, EntryKind kind) =>
        Entry(id: id, customerId: nena.id, kind: kind, amount: 100, at: at);
    final book = bookOf(
      <Customer>[nena],
      <Entry>[e('a', EntryKind.utang), e('b', EntryKind.bayad)],
    );
    expect(book.entriesFor(nena.id).map((x) => x.id), <String>['a', 'b']);
  });

  test('the customer limit wins over the store default; zero falls back', () {
    final book = bookOf(<Customer>[nena, boyet], const <Entry>[]);
    expect(book.limitFor(nena), 50000);
    expect(book.limitFor(boyet), 20000);
    final none = book.copyWith(settings: const Settings(defaultLimit: 0));
    expect(none.limitFor(nena), 0);
  });

  test('names match ignoring case and spacing', () {
    final book = bookOf(<Customer>[nena], const <Entry>[]);
    expect(book.customerByName('  aling   NENA ')?.id, nena.id);
    expect(book.customerByName('Aling Nene'), isNull);
  });

  test('withCustomer replaces by id and appends when new', () {
    var book = bookOf(<Customer>[nena], const <Entry>[]);
    book = book.withCustomer(nena.copyWith(onHold: true));
    expect(book.customers, hasLength(1));
    expect(book.customers.single.onHold, isTrue);
    book = book.withCustomer(boyet);
    expect(book.customers, hasLength(2));
  });

  test('deleting a customer erases every line about them', () {
    final book = bookOf(
      <Customer>[nena, boyet],
      <Entry>[utang(nena, 10, 1), utang(boyet, 20, 1), bayad(nena, 5, 0)],
    ).withoutCustomer(nena.id);
    expect(book.customers.single.id, boyet.id);
    expect(book.entries.single.customerId, boyet.id);
    expect(jsonEncode(book.toJson()), isNot(contains('Aling Nena')));
  });

  test('settings are pulled into a workable range', () {
    final s = const Settings(
      termsDays: 40,
      stopDays: 10,
      nearLimitPercent: 250,
      reminderGapDays: 0,
      defaultLimit: -5,
    ).normalized();
    expect(s.termsDays, 40);
    expect(s.stopDays, 40, reason: 'stop line never sits before the terms');
    expect(s.nearLimitPercent, 100);
    expect(s.reminderGapDays, 1);
    expect(s.defaultLimit, 0);
  });

  group('storage format', () {
    final book = bookOf(
      <Customer>[
        nena.copyWith(phone: '0917 123 4567', lastRemindedAt: daysAgo(2)),
        boyet.copyWith(onHold: true),
      ],
      <Entry>[
        utang(nena, 150, 20, note: 'bigas, sardinas'),
        bayad(nena, 100, 5),
        writeOff(boyet, 30, 1),
      ],
      settings: const Settings(
        storeName: 'Tindahan ni Nanay',
        gcashNumber: '09171234567',
        gcashName: 'M. Santos',
        defaultLimit: 30000,
        termsDays: 7,
        stopDays: 21,
      ),
    );

    test('survives a round trip through JSON text', () {
      final back = Book.fromJson(jsonDecode(jsonEncode(book.toJson())));
      expect(jsonEncode(back.toJson()), jsonEncode(book.toJson()));
      expect(back.balanceOf(nena.id), 5000);
      expect(back.customers.last.onHold, isTrue);
      expect(back.settings.termsDays, 7);
      expect(back.customers.first.lastRemindedAt, daysAgo(2));
    });

    Map<String, Object?> doc() =>
        jsonDecode(jsonEncode(book.toJson())) as Map<String, Object?>;

    void rejects(String what, void Function(Map<String, Object?>) damage) {
      test('refuses a book where $what', () {
        final d = doc();
        damage(d);
        expect(() => Book.fromJson(d), throwsFormatException);
      });
    }

    List<Object?> entries(Map<String, Object?> d) =>
        d['entries']! as List<Object?>;
    Map<String, Object?> first(Map<String, Object?> d) =>
        entries(d).first! as Map<String, Object?>;

    rejects('the version is newer', (d) => d['version'] = 2);
    rejects('the entries list is missing', (d) => d.remove('entries'));
    rejects('an amount is negative', (d) => first(d)['amount'] = -100);
    rejects('an amount is a fraction', (d) => first(d)['amount'] = 10.5);
    rejects('a kind is unknown', (d) => first(d)['kind'] = 'gift');
    rejects('a date is unreadable', (d) => first(d)['at'] = 'kahapon');
    rejects('a line has no customer', (d) => first(d)['customerId'] = 'zz');
    rejects('two customers share an id', (d) {
      final customers = d['customers']! as List<Object?>;
      customers.add(customers.first);
    });

    test('refuses something that is not a book at all', () {
      expect(() => Book.fromJson(<Object?>[]), throwsFormatException);
      expect(() => Book.fromJson(null), throwsFormatException);
    });
  });
}
