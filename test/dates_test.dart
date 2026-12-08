import 'package:flutter_test/flutter_test.dart';
import 'package:utang_ledger/domain/dates.dart';

void main() {
  test('days are calendar days, not 24-hour periods', () {
    expect(daysBetween(DateTime(2026, 12, 8, 1), DateTime(2026, 12, 8, 23)), 0);
    expect(
      daysBetween(DateTime(2026, 12, 7, 23, 59), DateTime(2026, 12, 8, 0, 1)),
      1,
    );
  });

  test('counts across month and year ends', () {
    expect(daysBetween(DateTime(2026, 11, 30), DateTime(2026, 12, 1)), 1);
    expect(daysBetween(DateTime(2026, 12, 31), DateTime(2027, 1, 1)), 1);
    expect(daysBetween(DateTime(2028, 2, 28), DateTime(2028, 3, 1)), 2);
    expect(daysBetween(DateTime(2026, 1, 1), DateTime(2026, 12, 8)), 341);
  });

  test('a line dated after today is zero days old, never negative', () {
    expect(daysBetween(DateTime(2026, 12, 9), DateTime(2026, 12, 8)), 0);
  });

  test('formats', () {
    expect(formatIsoDate(DateTime(2026, 3, 5)), '2026-03-05');
    expect(formatDay(DateTime(2026, 3, 5)), '5 Mar 2026');
  });
}
