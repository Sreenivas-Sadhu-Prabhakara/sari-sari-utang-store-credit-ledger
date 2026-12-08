import 'package:flutter_test/flutter_test.dart';
import 'package:utang_ledger/domain/credit_check.dart';
import 'package:utang_ledger/domain/ledger.dart';

import 'fixtures.dart';

/// Store defaults used throughout: limit ₱500, terms 15 days, stop 30 days,
/// near-limit at 80%.
void main() {
  CreditCheck check(Book book, Customer c, int pesos) =>
      safeToExtend(book, c, pesos * 100, today);

  group('limit flag', () {
    test('steps through ok, near, at and over using whole centavos', () {
      expect(limitFlag(0, 50000, 80), LimitFlag.ok);
      expect(limitFlag(39999, 50000, 80), LimitFlag.ok);
      expect(limitFlag(40000, 50000, 80), LimitFlag.near);
      expect(limitFlag(49999, 50000, 80), LimitFlag.near);
      expect(limitFlag(50000, 50000, 80), LimitFlag.full);
      expect(limitFlag(50001, 50000, 80), LimitFlag.over);
      expect(limitFlag(-2000, 50000, 80), LimitFlag.ok);
      expect(limitFlag(99999, 0, 80), LimitFlag.noLimit);
    });
  });

  group('safe to extend?', () {
    test('YES: small balance, recent utang, room to spare', () {
      final book = bookOf(<Customer>[nena], <Entry>[utang(nena, 100, 3)]);
      final c = check(book, nena, 50);
      expect(c.verdict, Verdict.yes);
      expect(c.reasons, isEmpty);
      expect(c.balance, 10000);
      expect(c.balanceAfter, 15000);
      expect(c.room, 40000);
      expect(c.oldestDays, 3);
    });

    test('YES for a brand-new customer with nothing on the book', () {
      final c = check(bookOf(<Customer>[nena], const <Entry>[]), nena, 0);
      expect(c.verdict, Verdict.yes);
      expect(c.room, 50000);
      expect(c.oldestDays, isNull);
    });

    test('CAREFUL exactly at 80% of the limit, YES one centavo under', () {
      final book = bookOf(<Customer>[nena], <Entry>[utang(nena, 300, 3)]);
      // ₱300 + ₱100 = ₱400 = 80% of ₱500.
      final at = safeToExtend(book, nena, 10000, today);
      expect(at.verdict, Verdict.careful);
      expect(at.reasons.single.code, ReasonCode.nearLimit);
      expect(at.reasons.single.message, contains('80%'));
      expect(safeToExtend(book, nena, 9999, today).verdict, Verdict.yes);
    });

    test('a sale that lands exactly on the limit is CAREFUL, not NO', () {
      final book = bookOf(<Customer>[nena], <Entry>[utang(nena, 300, 3)]);
      expect(check(book, nena, 200).verdict, Verdict.careful);
    });

    test('NO when the sale would go over, and it says by how much', () {
      final book = bookOf(<Customer>[nena], <Entry>[utang(nena, 420, 3)]);
      final c = check(book, nena, 100);
      expect(c.verdict, Verdict.no);
      expect(c.reasons.single.code, ReasonCode.overLimit);
      expect(c.reasons.single.message, contains('₱20.00 over'));
      expect(
        c.reasons.single.message,
        contains('Most you can add now: ₱80.00'),
      );
      expect(c.room, 8000);
    });

    test('NO with nothing typed when the balance is already at the limit', () {
      final book = bookOf(<Customer>[nena], <Entry>[utang(nena, 500, 3)]);
      final c = check(book, nena, 0);
      expect(c.verdict, Verdict.no);
      expect(c.reasons.single.code, ReasonCode.atLimit);
      expect(c.room, 0);
    });

    test('NO when already over, with the overshoot named', () {
      final book = bookOf(<Customer>[nena], <Entry>[utang(nena, 560, 3)]);
      final c = check(book, nena, 0);
      expect(c.verdict, Verdict.no);
      expect(c.reasons.single.message, contains('₱60.00 over'));
      expect(c.room, 0);
    });

    test('the customer limit replaces the store default', () {
      final book = bookOf(<Customer>[boyet], <Entry>[utang(boyet, 150, 2)]);
      // Boyet's own limit is ₱200.
      expect(check(book, boyet, 60).verdict, Verdict.no);
      expect(check(book, boyet, 5).verdict, Verdict.yes);
      expect(check(book, boyet, 10).verdict, Verdict.careful);
    });

    test('age of the oldest unpaid utang: 15 ok, 16 careful, 30 careful, '
        '31 no', () {
      Verdict at(int days) => check(
        bookOf(<Customer>[nena], <Entry>[utang(nena, 50, days)]),
        nena,
        10,
      ).verdict;
      expect(at(15), Verdict.yes);
      expect(at(16), Verdict.careful);
      expect(at(30), Verdict.careful);
      expect(at(31), Verdict.no);
    });

    test('age is measured on what is still unpaid, not on the first line', () {
      // The 40-day-old utang was paid in full; only 4-day-old utang is open.
      final book = bookOf(
        <Customer>[nena],
        <Entry>[utang(nena, 100, 40), bayad(nena, 100, 20), utang(nena, 50, 4)],
      );
      final c = check(book, nena, 10);
      expect(c.oldestDays, 4);
      expect(c.verdict, Verdict.yes);
    });

    test('NO when on hold, whatever the balance', () {
      final held = nena.copyWith(onHold: true);
      final c = check(bookOf(<Customer>[held], const <Entry>[]), held, 10);
      expect(c.verdict, Verdict.no);
      expect(c.reasons.single.code, ReasonCode.onHold);
    });

    test('CAREFUL when no limit is set anywhere', () {
      final book = bookOf(
        <Customer>[nena],
        <Entry>[utang(nena, 9000, 2)],
        settings: const Settings(defaultLimit: 0),
      );
      final c = check(book, nena, 100);
      expect(c.verdict, Verdict.careful);
      expect(c.reasons.single.code, ReasonCode.noLimitSet);
      expect(c.room, isNull);
    });

    test('every reason is listed, the most serious first', () {
      final held = nena.copyWith(onHold: true);
      final book = bookOf(<Customer>[held], <Entry>[utang(held, 480, 45)]);
      final c = check(book, held, 50);
      expect(c.verdict, Verdict.no);
      expect(c.has(ReasonCode.onHold), isTrue);
      expect(c.has(ReasonCode.overLimit), isTrue);
      expect(c.has(ReasonCode.pastStopDays), isTrue);
      expect(c.reasons.every((r) => r.verdict == Verdict.no), isTrue);

      final mixed = bookOf(<Customer>[nena], <Entry>[utang(nena, 480, 20)]);
      final m = check(mixed, nena, 50);
      expect(m.reasons.map((r) => r.code), <ReasonCode>[
        ReasonCode.overLimit,
        ReasonCode.pastTerms,
      ]);
    });

    test(
      'a customer who has paid ahead has the whole limit plus the advance',
      () {
        final book = bookOf(
          <Customer>[nena],
          <Entry>[utang(nena, 100, 9), bayad(nena, 150, 2)],
        );
        final c = check(book, nena, 540);
        expect(c.balance, -5000);
        expect(c.room, 55000);
        expect(c.verdict, Verdict.careful, reason: '₱490 of ₱500 = 98%');
        expect(check(book, nena, 551).verdict, Verdict.no);
      },
    );

    test('the thresholds are the store settings, not constants', () {
      final entries = <Entry>[utang(nena, 100, 10)];
      const strict = Settings(
        defaultLimit: 12000,
        termsDays: 7,
        stopDays: 9,
        nearLimitPercent: 50,
      );
      expect(
        check(bookOf(<Customer>[nena], entries), nena, 10).verdict,
        Verdict.yes,
      );
      final c = check(
        bookOf(<Customer>[nena], entries, settings: strict),
        nena,
        10,
      );
      expect(c.verdict, Verdict.no);
      expect(c.has(ReasonCode.pastStopDays), isTrue);
      expect(c.has(ReasonCode.nearLimit), isTrue);
    });

    test('the largest amounts stay exact integers', () {
      const big = Customer(id: 'big', name: 'Big', limit: 100000000);
      final book = bookOf(<Customer>[big], <Entry>[utang(big, 799999, 1)]);
      expect(safeToExtend(book, big, 99, today).verdict, Verdict.yes);
      expect(safeToExtend(book, big, 100, today).verdict, Verdict.careful);
    });
  });
}
