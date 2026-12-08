import 'package:flutter_test/flutter_test.dart';
import 'package:utang_ledger/domain/money.dart';

void main() {
  group('parsePeso', () {
    const cases = <String, int?>{
      '120': 12000,
      '120.5': 12050,
      '120.50': 12050,
      '0.05': 5,
      '₱1,250.75': 125075,
      'P 80': 8000,
      'php 80': 8000,
      ' 15 ': 1500,
      '0': 0,
      '1000000': 100000000,
      // rejected
      '1000000.01': null,
      '12.345': null,
      '-5': null,
      '1e3': null,
      'abc': null,
      '': null,
      '.50': null,
      '12.': null,
      '99999999999999999999': null,
    };
    cases.forEach((input, expected) {
      test('"$input" → $expected', () => expect(parsePeso(input), expected));
    });

    test('a figure a double cannot hold exactly still parses exactly', () {
      // 0.1 + 0.2 != 0.3 in binary floating point; here it is 10 + 20 = 30.
      expect(parsePeso('0.1')! + parsePeso('0.2')!, parsePeso('0.3'));
      expect(parsePeso('1.15'), 115);
      expect(parsePeso('4.35'), 435);
    });
  });

  test('formatPeso groups thousands and keeps two decimals', () {
    expect(formatPeso(0), '₱0.00');
    expect(formatPeso(5), '₱0.05');
    expect(formatPeso(12050), '₱120.50');
    expect(formatPeso(100000), '₱1,000.00');
    expect(formatPeso(123456789), '₱1,234,567.89');
    expect(formatPeso(-1200), '-₱12.00');
  });

  test('centavosToDecimal is a plain number for spreadsheets', () {
    expect(centavosToDecimal(123450), '1234.50');
    expect(centavosToDecimal(-5), '-0.05');
    expect(centavosToDecimal(0), '0.00');
  });

  test('parse and format round-trip', () {
    for (final c in <int>[1, 99, 100, 12345, 99999999, maxAmount]) {
      expect(parsePeso(formatPeso(c)), c);
    }
  });
}
