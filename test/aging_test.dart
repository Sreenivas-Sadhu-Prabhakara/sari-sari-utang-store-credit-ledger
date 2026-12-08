import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:utang_ledger/domain/aging.dart';
import 'package:utang_ledger/domain/ledger.dart';

import 'fixtures.dart';

void main() {
  group('oldest-first settlement', () {
    test('a payment clears the oldest utang before touching newer lines', () {
      // ₱100 (20 days ago) + ₱50 (10 days ago), then ₱120 paid.
      // The ₱100 line is gone; ₱20 comes off the ₱50 line → ₱30 open.
      final book = bookOf(
        <Customer>[nena],
        <Entry>[utang(nena, 100, 20), utang(nena, 50, 10), bayad(nena, 120, 5)],
      );
      final s = standingOf(book, nena);
      expect(s.open, hasLength(1));
      expect(s.open.single.remaining, 3000);
      expect(s.oldestDays(today), 10);
      expect(s.balance, 3000);
      expect(s.advance, 0);
    });

    test('a part payment leaves the oldest line open with what is left', () {
      final book = bookOf(
        <Customer>[nena],
        <Entry>[utang(nena, 100, 20), utang(nena, 50, 10), bayad(nena, 40, 5)],
      );
      final s = standingOf(book, nena);
      expect(s.open.map((l) => l.remaining), <int>[6000, 5000]);
      expect(s.oldestDays(today), 20);
    });

    test('an overpayment is held and taken off the next utang', () {
      final book = bookOf(
        <Customer>[nena],
        <Entry>[utang(nena, 100, 20), bayad(nena, 150, 15)],
      );
      final ahead = standingOf(book, nena);
      expect(ahead.open, isEmpty);
      expect(ahead.advance, 5000);
      expect(ahead.balance, -5000);
      expect(ahead.oldestDays(today), isNull);

      final later = standingOf(book.withEntry(utang(nena, 80, 3)), nena);
      expect(later.advance, 0);
      expect(later.open.single.remaining, 3000);
      expect(later.oldestDays(today), 3, reason: 'aged from the new line');
    });

    test('a payment only settles utang that existed when it was made', () {
      // Paid ₱50 ten days ago against a ₱50 line; the utang taken 2 days ago
      // is still fully open even though the payment was typed in afterwards.
      final book = bookOf(
        <Customer>[nena],
        <Entry>[utang(nena, 50, 12), utang(nena, 70, 2), bayad(nena, 50, 10)],
      );
      final s = standingOf(book, nena);
      expect(s.open.single.remaining, 7000);
      expect(s.oldestDays(today), 2);
    });

    test('a write-off settles like a payment and is counted as bad debt', () {
      final book = bookOf(
        <Customer>[nena],
        <Entry>[
          utang(nena, 300, 90),
          bayad(nena, 100, 60),
          writeOff(nena, 200, 1),
        ],
      );
      final s = standingOf(book, nena);
      expect(s.balance, 0);
      expect(s.open, isEmpty);
      expect(s.writtenOff, 20000);
    });

    test('whatever the order of lines, the standing equals the plain sum', () {
      final random = Random(219);
      for (var round = 0; round < 200; round++) {
        final entries = <Entry>[
          for (var i = 0; i < 1 + random.nextInt(12); i++)
            switch (random.nextInt(5)) {
              0 ||
              1 ||
              2 => utang(nena, 1 + random.nextInt(300), random.nextInt(90)),
              3 => bayad(nena, 1 + random.nextInt(400), random.nextInt(90)),
              _ => writeOff(nena, 1 + random.nextInt(100), random.nextInt(90)),
            },
        ];
        final book = bookOf(<Customer>[nena], entries);
        final s = standingOf(book, nena);
        expect(s.balance, book.balanceOf(nena.id), reason: 'round $round');
        expect(s.advance == 0 || s.open.isEmpty, isTrue);
        expect(s.open.every((l) => l.remaining > 0), isTrue);
        expect(
          s.open.every((l) => l.remaining <= l.entry.amount),
          isTrue,
          reason: 'a line never owes more than it was written for',
        );
      }
    });
  });

  group('buckets', () {
    test('edges fall in the younger bucket', () {
      const expected = <int, int>{
        0: 0, 7: 0, 8: 1, 15: 1, 16: 2, 30: 2, 31: 3, 60: 3, 61: 4, 400: 4, //
      };
      expected.forEach((days, bucket) {
        expect(bucketFor(days), bucket, reason: '$days days');
      });
    });

    test('labels', () {
      expect(
        <String>[for (var i = 0; i < bucketCount; i++) bucketLabel(i)],
        <String>[
          '0–7 days',
          '8–15 days',
          '16–30 days',
          '31–60 days',
          '61+ days',
        ],
      );
    });

    test('open amounts land in the bucket of their own age', () {
      final book = bookOf(
        <Customer>[nena],
        <Entry>[
          utang(nena, 10, 70),
          utang(nena, 20, 45),
          utang(nena, 30, 16),
          utang(nena, 40, 8),
          utang(nena, 50, 0),
          bayad(nena, 4, 0),
        ],
      );
      final s = standingOf(book, nena);
      // The ₱4 comes off the 70-day line.
      expect(s.buckets(today), <int>[5000, 4000, 3000, 2000, 600]);
      expect(s.olderThan(15, today), 5600);
      expect(s.olderThan(30, today), 2600);
    });
  });

  group('report', () {
    final book = bookOf(
      <Customer>[nena, boyet, const Customer(id: 'c3', name: 'Mang Tonyo')],
      <Entry>[
        utang(nena, 200, 40),
        bayad(nena, 50, 20),
        utang(nena, 60, 5),
        utang(boyet, 90, 12),
        utang(const Customer(id: 'c3', name: 'Mang Tonyo'), 100, 9),
        bayad(const Customer(id: 'c3', name: 'Mang Tonyo'), 130, 1),
      ],
    );
    final report = agingReport(book, today);

    test('totals per bucket and overall', () {
      // Nena: ₱150 at 40 days, ₱60 at 5 days. Boyet: ₱90 at 12 days.
      expect(report.totals, <int>[6000, 9000, 0, 15000, 0]);
      expect(report.receivable, 30000);
    });

    test('overdue and past-stop use the store settings (15 and 30 days)', () {
      expect(report.overdue, 15000);
      expect(report.pastStop, 15000);
      final strict = agingReport(
        book.copyWith(settings: const Settings(termsDays: 7, stopDays: 45)),
        today,
      );
      expect(strict.overdue, 24000);
      expect(strict.pastStop, 0);
    });

    test('rows are the customers who owe, oldest debt first', () {
      expect(report.rows.map((r) => r.customer.name), <String>[
        'Aling Nena',
        'Boyet',
      ]);
      expect(report.rows.first.oldestDays, 40);
      expect(report.rows.first.total, 21000);
    });

    test('an advance is reported apart, never netted off the receivable', () {
      expect(report.advances, 3000);
      expect(report.receivable, 30000);
    });

    test('an empty book ages to nothing', () {
      final empty = agingReport(Book.empty, today);
      expect(empty.rows, isEmpty);
      expect(empty.receivable, 0);
    });
  });
}
