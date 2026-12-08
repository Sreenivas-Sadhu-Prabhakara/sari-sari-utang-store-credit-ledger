import 'package:flutter_test/flutter_test.dart';
import 'package:utang_ledger/domain/ledger.dart';
import 'package:utang_ledger/domain/reminder.dart';

import 'fixtures.dart';

void main() {
  group('Philippine mobile numbers', () {
    const cases = <String, String?>{
      '09171234567': '09171234567',
      '0917 123 4567': '09171234567',
      '0917-123-4567': '09171234567',
      '+63 917 123 4567': '09171234567',
      '639171234567': '09171234567',
      '9171234567': '09171234567',
      '(0917) 123.4567': '09171234567',
      // not a mobile number
      '0917123456': null,
      '091712345678': null,
      '08171234567': null,
      '02 8123 4567': null,
      '+1 917 123 4567': null,
      'gcash': null,
      '': null,
    };
    cases.forEach((input, expected) {
      test('"$input" → $expected', () {
        expect(normalizePhMobile(input), expected);
      });
    });
  });

  group('collect-request message', () {
    const settings = Settings(
      storeName: 'Tindahan ni Nanay',
      gcashNumber: '+63 917 123 4567',
      gcashName: 'M. Santos',
    );

    String? text(
      int balance, {
      ReminderLanguage language = ReminderLanguage.tagalog,
      Settings s = settings,
      DateTime? oldest,
    }) => collectRequestText(
      customer: nena,
      balance: balance,
      settings: s,
      language: language,
      oldestDate: oldest,
    );

    test('never asks for money that is not owed', () {
      expect(text(0), isNull);
      expect(text(-5000), isNull);
      for (final language in ReminderLanguage.values) {
        expect(text(0, language: language), isNull);
      }
    });

    test('names the customer, the amount, the store and where to pay', () {
      for (final language in ReminderLanguage.values) {
        final t = text(23050, language: language, oldest: daysAgo(20))!;
        expect(t, contains('Aling Nena'), reason: language.label);
        expect(t, contains('₱230.50'), reason: language.label);
        expect(t, contains('Tindahan ni Nanay'), reason: language.label);
        expect(t, contains('GCash'), reason: language.label);
        expect(t, contains('09171234567 (M. Santos)'), reason: language.label);
        expect(t, contains('18 Nov 2026'), reason: language.label);
        expect(t, contains('reference number'), reason: language.label);
      }
    });

    test('the Tagalog wording, in full', () {
      expect(
        text(23050, oldest: daysAgo(20)),
        'Magandang araw po, Aling Nena. Paalala lang po mula sa Tindahan ni '
        'Nanay: ₱230.50 po ang balanse ng utang ninyo sa tindahan, mula pa '
        'noong 18 Nov 2026. Puwede po ninyong bayaran sa GCash: 09171234567 '
        '(M. Santos). Pakisend na lang po ang reference number pagkabayad. '
        'Maraming salamat po!',
      );
    });

    test('with no GCash number it asks for payment at the store instead', () {
      for (final language in ReminderLanguage.values) {
        final t = text(1000, language: language, s: const Settings())!;
        expect(t, isNot(contains('GCash')), reason: language.label);
        expect(t, anyOf(contains('tindahan'), contains('store')));
      }
    });

    test('a GCash number that is not a mobile number is never printed', () {
      final t = text(1000, s: const Settings(gcashNumber: '12345'))!;
      expect(t, isNot(contains('12345')));
      expect(t, isNot(contains('GCash')));
    });

    test('works without a store name, account name or oldest date', () {
      final t = text(
        1000,
        language: ReminderLanguage.english,
        s: const Settings(gcashNumber: '09171234567'),
      );
      expect(
        t,
        'Good day, Aling Nena. A gentle reminder: your store-credit balance '
        'is ₱10.00. You can pay by GCash to 09171234567. Please send the '
        'reference number after paying. Thank you!',
      );
    });
  });

  group('reminder list', () {
    test('due = past terms and not reminded within the gap', () {
      const tonyo = Customer(id: 'c3', name: 'Mang Tonyo');
      const liza = Customer(id: 'c4', name: 'Liza');
      const paid = Customer(id: 'c5', name: 'Bayad Na');
      final book = bookOf(
        <Customer>[
          nena, // 20 days old, never reminded → due
          boyet.copyWith(lastRemindedAt: daysAgo(1)), // reminded yesterday
          tonyo.copyWith(lastRemindedAt: daysAgo(3)), // gap of 3 reached → due
          liza, // only 5 days old → not overdue
          paid, // settled → not listed
        ],
        <Entry>[
          utang(nena, 100, 20),
          utang(boyet, 100, 40),
          utang(tonyo, 100, 25),
          utang(liza, 100, 5),
          utang(paid, 100, 50),
          bayad(paid, 100, 45),
        ],
      );
      final list = reminderList(book, today);
      expect(list.map((i) => i.customer.name), <String>[
        'Mang Tonyo',
        'Aling Nena',
        'Boyet',
        'Liza',
      ]);
      expect(list.map((i) => i.due), <bool>[true, true, false, false]);
      expect(list[2].overdue, isTrue);
      expect(list[2].daysSinceReminded, 1);
      expect(list[3].overdue, isFalse);
      expect(list[1].daysSinceReminded, isNull);
    });

    test('nobody owes → empty list', () {
      expect(reminderList(Book.empty, today), isEmpty);
    });
  });
}
