/// GCash collect-request reminders.
///
/// The app writes the message and hands it over. **It never sends anything and
/// never contacts GCash.** The owner copies or shares the text from their own
/// Messenger, SMS or Viber, privately, to the customer who owes.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'aging.dart';
import 'dates.dart';
import 'ledger.dart';
import 'money.dart';

enum ReminderLanguage {
  tagalog('Tagalog'),
  english('English'),
  cebuano('Cebuano');

  const ReminderLanguage(this.label);
  final String label;
}

/// Reads a Philippine mobile number the ways people type it — `0917 123 4567`,
/// `+63 917 123 4567`, `639171234567`, `9171234567` — and returns it as the
/// 11 digits `09171234567`. Null if it is not a mobile number.
String? normalizePhMobile(String input) {
  var digits = input.replaceAll(RegExp(r'[\s\-().]'), '');
  if (digits.startsWith('+')) digits = digits.substring(1);
  if (!RegExp(r'^\d+$').hasMatch(digits)) return null;
  if (digits.startsWith('63') && digits.length == 12) {
    digits = '0${digits.substring(2)}';
  } else if (digits.startsWith('9') && digits.length == 10) {
    digits = '0$digits';
  }
  return RegExp(r'^09\d{9}$').hasMatch(digits) ? digits : null;
}

/// Writes the collect-request message for a customer who owes [balance].
///
/// Returns null when [balance] is zero or negative: the app never asks a
/// customer for money they do not owe.
///
/// The message names the amount, the date of the oldest unpaid utang when it
/// is known, and — only if the store has entered one — the store's GCash
/// number and account name so the customer can check who they are paying.
String? collectRequestText({
  required Customer customer,
  required int balance,
  required Settings settings,
  required ReminderLanguage language,
  DateTime? oldestDate,
}) {
  if (balance <= 0) return null;
  final name = customer.name.trim();
  final store = settings.storeName.isEmpty ? null : settings.storeName;
  final amount = formatPeso(balance);
  final since = oldestDate == null ? null : formatDay(oldestDate);
  final number = normalizePhMobile(settings.gcashNumber);
  final gcash = number == null
      ? null
      : settings.gcashName.isEmpty
      ? number
      : '$number (${settings.gcashName})';

  switch (language) {
    case ReminderLanguage.tagalog:
      return <String>[
        'Magandang araw po, $name.',
        'Paalala lang po${store == null ? '' : ' mula sa $store'}: '
            '$amount po ang balanse ng utang ninyo sa tindahan'
            '${since == null ? '' : ', mula pa noong $since'}.',
        if (gcash != null) ...<String>[
          'Puwede po ninyong bayaran sa GCash: $gcash.',
          'Pakisend na lang po ang reference number pagkabayad.',
        ] else
          'Pakibayaran po sa tindahan kapag may pagkakataon.',
        'Maraming salamat po!',
      ].join(' ');
    case ReminderLanguage.english:
      return <String>[
        'Good day, $name.',
        'A gentle reminder${store == null ? '' : ' from $store'}: '
            'your store-credit balance is $amount'
            '${since == null ? '' : ', with the oldest item from $since'}.',
        if (gcash != null) ...<String>[
          'You can pay by GCash to $gcash.',
          'Please send the reference number after paying.',
        ] else
          'Please settle it at the store when you can.',
        'Thank you!',
      ].join(' ');
    case ReminderLanguage.cebuano:
      return <String>[
        'Maayong adlaw, $name.',
        'Pahinumdom lang${store == null ? '' : ' gikan sa $store'}: '
            '$amount ang balanse sa imong utang sa tindahan'
            '${since == null ? '' : ', sukad pa niadtong $since'}.',
        if (gcash != null) ...<String>[
          'Pwede nimo bayran sa GCash: $gcash.',
          'Palihog ipadala ang reference number human makabayad.',
        ] else
          'Palihog bayri sa tindahan kon makahimo na.',
        'Daghang salamat!',
      ].join(' ');
  }
}

/// One customer on the reminders list.
class ReminderItem {
  const ReminderItem({
    required this.standing,
    required this.oldestDays,
    required this.overdue,
    required this.daysSinceReminded,
    required this.due,
  });

  final Standing standing;
  final int oldestDays;

  /// The oldest unpaid utang is past the store's terms.
  final bool overdue;

  /// Null if never reminded.
  final int? daysSinceReminded;

  /// Overdue, and not reminded within the store's reminder gap.
  final bool due;

  Customer get customer => standing.customer;
  int get balance => standing.balance;
}

/// Everyone who owes, with the ones to remind today first.
///
/// A customer is **due** for a reminder when their oldest unpaid utang is past
/// `termsDays` and they have not been reminded in the last `reminderGapDays`.
/// The gap exists so the list never nudges the owner to chase the same person
/// every day.
List<ReminderItem> reminderList(Book book, DateTime today) {
  final items = <ReminderItem>[];
  for (final customer in book.customers) {
    final standing = standingOf(book, customer);
    final oldest = standing.oldestDays(today);
    if (oldest == null) continue;
    final reminded = customer.lastRemindedAt;
    final since = reminded == null ? null : daysBetween(reminded, today);
    final overdue = oldest > book.settings.termsDays;
    items.add(
      ReminderItem(
        standing: standing,
        oldestDays: oldest,
        overdue: overdue,
        daysSinceReminded: since,
        due:
            overdue &&
            (since == null || since >= book.settings.reminderGapDays),
      ),
    );
  }
  items.sort((a, b) {
    if (a.due != b.due) return a.due ? -1 : 1;
    final byAge = b.oldestDays.compareTo(a.oldestDays);
    return byAge != 0 ? byAge : b.balance.compareTo(a.balance);
  });
  return items;
}
