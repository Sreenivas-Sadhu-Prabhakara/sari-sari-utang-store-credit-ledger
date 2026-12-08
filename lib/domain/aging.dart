/// Receivables aging: which utang is still unpaid, and how old it is.
///
/// A payment is not tied to a particular line in a sari-sari listahan, so the
/// book settles **oldest utang first** (FIFO). What is left open after every
/// payment and write-off has been applied is what gets aged.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'dates.dart';
import 'ledger.dart';

/// Upper edge, in days, of every aging bucket but the last. The buckets are
/// 0–7, 8–15, 16–30, 31–60 and 61+ days: short, because sari-sari credit runs
/// from one payday to the next, not on 30/60/90-day invoices.
const List<int> agingEdges = <int>[7, 15, 30, 60];

/// Number of aging buckets.
const int bucketCount = 5;

/// `0–7 days`, `8–15 days`, … `61+ days`.
String bucketLabel(int index) {
  if (index >= agingEdges.length) return '${agingEdges.last + 1}+ days';
  final from = index == 0 ? 0 : agingEdges[index - 1] + 1;
  return '$from–${agingEdges[index]} days';
}

/// Which bucket a line that is [days] old falls in.
int bucketFor(int days) {
  for (var i = 0; i < agingEdges.length; i++) {
    if (days <= agingEdges[i]) return i;
  }
  return agingEdges.length;
}

/// An utang line that is not fully paid yet.
class OpenLine {
  const OpenLine(this.entry, this.remaining);

  final Entry entry;

  /// Centavos of this line still unpaid. Always positive.
  final int remaining;
}

/// Where one customer stands after oldest-first settlement.
class Standing {
  const Standing({
    required this.customer,
    required this.open,
    required this.advance,
    required this.writtenOff,
  });

  final Customer customer;

  /// Unpaid utang lines, oldest first.
  final List<OpenLine> open;

  /// Money the store is holding beyond everything owed. Zero or positive, and
  /// only ever positive when [open] is empty.
  final int advance;

  /// Total given up as bad debt on this customer.
  final int writtenOff;

  /// Total still owed (positive), or the advance held (negative).
  int get balance {
    var sum = -advance;
    for (final line in open) {
      sum += line.remaining;
    }
    return sum;
  }

  /// The day the oldest unpaid utang was taken, or null if nothing is open.
  DateTime? get oldestDate => open.isEmpty ? null : open.first.entry.at;

  /// Age in days of the oldest unpaid utang as of [today], or null.
  int? oldestDays(DateTime today) {
    final date = oldestDate;
    return date == null ? null : daysBetween(date, today);
  }

  /// Unpaid centavos per aging bucket as of [today].
  List<int> buckets(DateTime today) {
    final out = List<int>.filled(bucketCount, 0);
    for (final line in open) {
      out[bucketFor(daysBetween(line.entry.at, today))] += line.remaining;
    }
    return out;
  }

  /// Unpaid centavos on lines more than [days] days old as of [today].
  int olderThan(int days, DateTime today) {
    var sum = 0;
    for (final line in open) {
      if (daysBetween(line.entry.at, today) > days) sum += line.remaining;
    }
    return sum;
  }
}

/// Settles [customer]'s lines oldest-first and returns what is left.
///
/// Lines are walked in date order. A payment or write-off pays down the oldest
/// open utang at that point; anything beyond that is held as an advance and
/// taken off the next utang. The result always satisfies
/// `standing.balance == book.balanceOf(customer.id)`.
Standing standingOf(Book book, Customer customer) {
  final open = <OpenLine>[];
  var advance = 0;
  var writtenOff = 0;
  for (final entry in book.entriesFor(customer.id)) {
    if (entry.kind == EntryKind.utang) {
      final covered = advance < entry.amount ? advance : entry.amount;
      advance -= covered;
      if (entry.amount > covered) {
        open.add(OpenLine(entry, entry.amount - covered));
      }
      continue;
    }
    if (entry.kind == EntryKind.writeOff) writtenOff += entry.amount;
    var left = entry.amount;
    while (left > 0 && open.isNotEmpty) {
      final oldest = open.first;
      if (oldest.remaining > left) {
        open[0] = OpenLine(oldest.entry, oldest.remaining - left);
        left = 0;
      } else {
        left -= oldest.remaining;
        open.removeAt(0);
      }
    }
    advance += left;
  }
  return Standing(
    customer: customer,
    open: open,
    advance: advance,
    writtenOff: writtenOff,
  );
}

/// One customer's row in the aging report.
class AgingRow {
  const AgingRow({
    required this.standing,
    required this.buckets,
    required this.oldestDays,
  });

  final Standing standing;
  final List<int> buckets;
  final int oldestDays;

  Customer get customer => standing.customer;
  int get total => standing.balance;
}

/// The whole book, aged as of one day.
class AgingReport {
  const AgingReport({
    required this.asOf,
    required this.rows,
    required this.totals,
    required this.overdue,
    required this.pastStop,
    required this.advances,
    required this.writtenOff,
  });

  final DateTime asOf;

  /// Customers who owe something, oldest debt first.
  final List<AgingRow> rows;

  /// Unpaid centavos per bucket across all customers.
  final List<int> totals;

  /// Unpaid centavos older than the store's terms.
  final int overdue;

  /// Unpaid centavos older than the store's stop line.
  final int pastStop;

  /// Money held for customers who have paid ahead. Not netted off the
  /// receivable: one customer's advance does not pay another's utang.
  final int advances;

  /// Total written off as bad debt across all customers.
  final int writtenOff;

  /// Everything customers owe the store.
  int get receivable {
    var sum = 0;
    for (final t in totals) {
      sum += t;
    }
    return sum;
  }
}

AgingReport agingReport(Book book, DateTime today) {
  final rows = <AgingRow>[];
  final totals = List<int>.filled(bucketCount, 0);
  var overdue = 0;
  var pastStop = 0;
  var advances = 0;
  var writtenOff = 0;
  for (final customer in book.customers) {
    final standing = standingOf(book, customer);
    advances += standing.advance;
    writtenOff += standing.writtenOff;
    final oldest = standing.oldestDays(today);
    if (oldest == null) continue;
    final buckets = standing.buckets(today);
    for (var i = 0; i < bucketCount; i++) {
      totals[i] += buckets[i];
    }
    overdue += standing.olderThan(book.settings.termsDays, today);
    pastStop += standing.olderThan(book.settings.stopDays, today);
    rows.add(
      AgingRow(standing: standing, buckets: buckets, oldestDays: oldest),
    );
  }
  rows.sort((a, b) {
    final byAge = b.oldestDays.compareTo(a.oldestDays);
    return byAge != 0 ? byAge : b.total.compareTo(a.total);
  });
  return AgingReport(
    asOf: today,
    rows: rows,
    totals: totals,
    overdue: overdue,
    pastStop: pastStop,
    advances: advances,
    writtenOff: writtenOff,
  );
}
