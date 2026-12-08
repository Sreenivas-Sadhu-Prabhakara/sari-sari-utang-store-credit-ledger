/// Money as whole centavos.
///
/// Every amount in the book is an `int` number of centavos. Nothing here or
/// anywhere else in the app does currency arithmetic in floating point, so a
/// long listahan adds up to the centavo.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// The largest single line the book accepts: ₱1,000,000.00. A sari-sari store
/// never writes a line this big; the cap exists to catch a slipped decimal.
const int maxAmount = 100000000;

final RegExp _decimal = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$');

/// Reads what a person typed into an amount field — `120`, `120.5`, `₱1,250.75`,
/// `P 80`, `php 80` — as centavos.
///
/// Returns null for anything that is not a plain non-negative amount with at
/// most two decimal places, or that is larger than [maxAmount]. The digits are
/// read as integers; the text never passes through a `double`.
int? parsePeso(String input) {
  var text = input.trim().toLowerCase().replaceAll(RegExp(r'[\s,]'), '');
  for (final prefix in const <String>['₱', 'php', 'p']) {
    if (text.startsWith(prefix)) {
      text = text.substring(prefix.length);
      break;
    }
  }
  final match = _decimal.firstMatch(text);
  if (match == null) return null;
  final pesos = match.group(1)!;
  if (pesos.length > 9) return null;
  final fraction = (match.group(2) ?? '').padRight(2, '0');
  final centavos = int.parse(pesos) * 100 + int.parse(fraction);
  return centavos > maxAmount ? null : centavos;
}

/// `123450` → `1,234.50`. No currency sign, with thousands separators.
String _grouped(int centavos) {
  final pesos = (centavos ~/ 100).toString();
  final cents = (centavos % 100).toString().padLeft(2, '0');
  final out = StringBuffer();
  for (var i = 0; i < pesos.length; i++) {
    if (i > 0 && (pesos.length - i) % 3 == 0) out.write(',');
    out.write(pesos[i]);
  }
  return '$out.$cents';
}

/// `123450` → `₱1,234.50`; a negative amount is written `-₱12.00`.
String formatPeso(int centavos) =>
    centavos < 0 ? '-₱${_grouped(-centavos)}' : '₱${_grouped(centavos)}';

/// `123450` → `1234.50`, for a spreadsheet column. Negative keeps its sign.
String centavosToDecimal(int centavos) {
  final abs = centavos.abs();
  final cents = (abs % 100).toString().padLeft(2, '0');
  return '${centavos < 0 ? '-' : ''}${abs ~/ 100}.$cents';
}
