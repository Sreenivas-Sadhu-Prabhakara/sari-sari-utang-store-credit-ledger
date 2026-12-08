/// The counter question: is it safe to extend more utang to this customer?
///
/// The answer is YES, CAREFUL or NO, always with the reasons, worked out from
/// four things the book already knows: the balance, the limit, the age of the
/// oldest unpaid utang, and whether the owner has put the customer on hold.
/// The thresholds are the store's own policy from [Settings]; none of them is
/// a legal rule.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'aging.dart';
import 'ledger.dart';
import 'money.dart';

enum Verdict { yes, careful, no }

/// Where a balance sits against a limit, with no new sale in the picture.
enum LimitFlag {
  /// No limit set for this customer or the store.
  noLimit('No limit'),
  ok('Within limit'),
  near('Near limit'),
  full('At limit'),
  over('Over limit');

  const LimitFlag(this.label);
  final String label;
}

/// Integer-only: `balance / limit >= nearPercent / 100` is tested as
/// `balance * 100 >= nearPercent * limit`.
LimitFlag limitFlag(int balance, int limit, int nearPercent) {
  if (limit <= 0) return LimitFlag.noLimit;
  if (balance > limit) return LimitFlag.over;
  if (balance == limit) return LimitFlag.full;
  if (balance * 100 >= nearPercent * limit) return LimitFlag.near;
  return LimitFlag.ok;
}

enum ReasonCode {
  onHold,
  overLimit,
  atLimit,
  pastStopDays,
  noLimitSet,
  nearLimit,
  pastTerms,
}

class Reason {
  const Reason(this.code, this.verdict, this.message);

  final ReasonCode code;

  /// How serious this reason is on its own.
  final Verdict verdict;

  /// One plain sentence with the numbers in it.
  final String message;
}

class CreditCheck {
  const CreditCheck({
    required this.verdict,
    required this.reasons,
    required this.balance,
    required this.amount,
    required this.limit,
    required this.oldestDays,
  });

  final Verdict verdict;

  /// Every reason that applies, most serious first. Empty when the answer is
  /// a clean yes.
  final List<Reason> reasons;

  /// Balance before the new sale.
  final int balance;

  /// The new utang being considered. Zero means "just checking".
  final int amount;

  /// The limit applied. Zero means none is set.
  final int limit;

  /// Age of the oldest unpaid utang, or null if nothing is open.
  final int? oldestDays;

  int get balanceAfter => balance + amount;

  /// How much more utang fits under the limit right now, before this sale.
  /// Null when there is no limit.
  int? get room {
    if (limit <= 0) return null;
    return balance >= limit ? 0 : limit - balance;
  }

  bool has(ReasonCode code) => reasons.any((r) => r.code == code);
}

/// Decides whether [amount] more utang (centavos, zero to just check the
/// standing) should be extended to [customer] as of [today].
///
/// NO when any of these holds:
///  * the customer is on hold;
///  * the balance is already at or over the limit, or this sale would take it
///    over;
///  * the oldest unpaid utang is more than `stopDays` old.
///
/// CAREFUL when none of those holds but any of these does:
///  * no limit is set for the customer or the store;
///  * the balance after this sale is at or above `nearLimitPercent` of the
///    limit;
///  * the oldest unpaid utang is more than `termsDays` old.
///
/// YES otherwise.
CreditCheck safeToExtend(
  Book book,
  Customer customer,
  int amount,
  DateTime today,
) {
  final settings = book.settings;
  final standing = standingOf(book, customer);
  final balance = standing.balance;
  final limit = book.limitFor(customer);
  final after = balance + amount;
  final oldest = standing.oldestDays(today);
  final reasons = <Reason>[];

  void add(ReasonCode code, Verdict verdict, String message) =>
      reasons.add(Reason(code, verdict, message));

  if (customer.onHold) {
    add(
      ReasonCode.onHold,
      Verdict.no,
      'On hold: no new utang until you lift the hold.',
    );
  }
  if (limit > 0) {
    if (after > limit && amount > 0) {
      final room = balance >= limit ? 0 : limit - balance;
      add(
        ReasonCode.overLimit,
        Verdict.no,
        'This sale goes ${formatPeso(after - limit)} over the '
        '${formatPeso(limit)} limit. Most you can add now: '
        '${formatPeso(room)}.',
      );
    } else if (balance >= limit) {
      add(
        ReasonCode.atLimit,
        Verdict.no,
        balance > limit
            ? 'Already ${formatPeso(balance - limit)} over the '
                  '${formatPeso(limit)} limit.'
            : 'Already at the ${formatPeso(limit)} limit. No room left.',
      );
    } else if (after * 100 >= settings.nearLimitPercent * limit) {
      add(
        ReasonCode.nearLimit,
        Verdict.careful,
        '${amount > 0 ? 'After this sale the balance is' : 'Balance is'} '
        '${after * 100 ~/ limit}% of the ${formatPeso(limit)} limit.',
      );
    }
  } else {
    add(
      ReasonCode.noLimitSet,
      Verdict.careful,
      'No credit limit is set for this customer or the store.',
    );
  }
  if (oldest != null && oldest > settings.stopDays) {
    add(
      ReasonCode.pastStopDays,
      Verdict.no,
      'Oldest unpaid utang is $oldest days old. '
      'Your stop line is ${settings.stopDays} days.',
    );
  } else if (oldest != null && oldest > settings.termsDays) {
    add(
      ReasonCode.pastTerms,
      Verdict.careful,
      'Oldest unpaid utang is $oldest days old. '
      'Your terms are ${settings.termsDays} days.',
    );
  }

  reasons.sort((a, b) => b.verdict.index.compareTo(a.verdict.index));
  return CreditCheck(
    verdict: reasons.isEmpty ? Verdict.yes : reasons.first.verdict,
    reasons: reasons,
    balance: balance,
    amount: amount,
    limit: limit,
    oldestDays: oldest,
  );
}
