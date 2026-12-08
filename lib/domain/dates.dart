/// Calendar days, counted the way a listahan counts them.
///
/// Aging is about wall-calendar days ("utang from the 3rd"), not 24-hour
/// periods, so every difference here is between dates, not instants.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

const List<String> monthNames = <String>[
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// The calendar day [at] falls on in the phone's own time zone, as a count of
/// days. Read locally, measured in UTC, so the count has no clock-shift gaps.
int dayNumber(DateTime at) =>
    DateTime.utc(at.year, at.month, at.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// Whole calendar days from [from] to [to]. Never negative: a line dated
/// after "today" (a phone whose clock was wrong) counts as zero days old.
int daysBetween(DateTime from, DateTime to) {
  final days = dayNumber(to) - dayNumber(from);
  return days < 0 ? 0 : days;
}

/// `2026-12-08`, for export files.
String formatIsoDate(DateTime at) {
  final m = at.month.toString().padLeft(2, '0');
  final d = at.day.toString().padLeft(2, '0');
  return '${at.year}-$m-$d';
}

/// `8 Dec 2026`, for screens and messages.
String formatDay(DateTime at) =>
    '${at.day} ${monthNames[at.month - 1]} ${at.year}';
