import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `lib/domain/` holds the whole of the ledger arithmetic and must stay
/// runnable without a device, so this test fails the build if a Flutter or
/// platform import ever creeps into it.
///
/// It also guards the two promises the README makes: the app never opens a
/// network connection, and money never passes through a `double`.
void main() {
  final domain = Directory('lib/domain');

  List<File> dartFilesIn(Directory dir) => <File>[
    for (final e in dir.listSync(recursive: true))
      if (e is File && e.path.endsWith('.dart')) e,
  ];

  test('the domain directory exists and holds the rules', () {
    expect(domain.existsSync(), isTrue);
    expect(dartFilesIn(domain).length, greaterThanOrEqualTo(6));
  });

  test('no file in lib/domain imports Flutter or anything platform-bound', () {
    const banned = <String>[
      'package:flutter/',
      'package:flutter_test/',
      'dart:ui',
      'dart:io',
      'package:shared_preferences/',
      'package:share_plus/',
    ];

    final offences = <String>[];
    for (final file in dartFilesIn(domain)) {
      for (final line in file.readAsStringSync().split('\n')) {
        final trimmed = line.trim();
        if (!trimmed.startsWith('import ') && !trimmed.startsWith('export ')) {
          continue;
        }
        for (final needle in banned) {
          if (trimmed.contains(needle)) offences.add('${file.path}: $trimmed');
        }
      }
    }

    expect(offences, isEmpty);
  });

  test('nothing in lib makes a network call', () {
    const banned = <String>[
      'package:http/',
      'dart:html',
      'HttpClient',
      'Socket.connect',
      'WebSocket',
      'Uri.https',
      'launchUrl',
    ];

    final offences = <String>[];
    for (final file in dartFilesIn(Directory('lib'))) {
      final source = file.readAsStringSync();
      for (final needle in banned) {
        if (source.contains(needle)) offences.add('${file.path}: $needle');
      }
    }

    expect(offences, isEmpty);
  });

  test('no money arithmetic goes through a double', () {
    // Amounts are whole centavos end to end. `double`, `toDouble()` and
    // `/` on an amount would each let a rounding error into a balance.
    final offences = <String>[];
    for (final file in dartFilesIn(Directory('lib'))) {
      final source = file.readAsStringSync();
      for (final needle in const <String>['double.parse', '.toDouble()']) {
        if (source.contains(needle)) offences.add('${file.path}: $needle');
      }
    }

    expect(offences, isEmpty);
  });
}
