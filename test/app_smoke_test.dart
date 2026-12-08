import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:utang_ledger/data/book_repository.dart';
import 'package:utang_ledger/data/book_store.dart';
import 'package:utang_ledger/domain/ledger.dart';
import 'package:utang_ledger/main.dart';

import 'fixtures.dart';

/// These drive the real widget tree over a book held in memory, so they cover
/// what the unit tests cannot: that the counter screens show the same numbers
/// the rules work out, and that nothing is sent anywhere.
///
/// `BookRepository.unavailable()` keeps the test off the storage plugin; the
/// store, the screens and the arithmetic are the real ones.
Future<BookStore> pumpApp(WidgetTester tester) async {
  // A cheap phone held in one hand at the counter.
  tester.view.physicalSize = const Size(420, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final store = BookStore(BookRepository.unavailable(), clock: () => today);
  await tester.pumpWidget(UtangApp(store: store));
  await tester.pumpAndSettle();
  return store;
}

/// A text field by the label the owner reads, so the tests do not depend on
/// the order fields happen to sit in the tree.
Finder fieldLabelled(String label) => find.byWidgetPredicate(
  (w) => w is TextField && w.decoration?.labelText == label,
  description: 'TextField labelled "$label"',
);

/// Adds a customer through the real sheet and lands on their page.
Future<void> addCustomer(
  WidgetTester tester, {
  required String name,
  String? phone,
  String? limitPesos,
}) async {
  await tester.tap(find.widgetWithText(FloatingActionButton, 'Add customer'));
  await tester.pumpAndSettle();
  await tester.enterText(fieldLabelled('Name'), name);
  if (phone != null) {
    await tester.enterText(fieldLabelled('Mobile number (optional)'), phone);
  }
  if (limitPesos != null) {
    await tester.enterText(
      fieldLabelled('Credit limit in pesos (optional)'),
      limitPesos,
    );
  }
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, 'Save customer'));
  await tester.pumpAndSettle();
}

/// Writes one line from the customer page.
Future<void> record(
  WidgetTester tester, {
  required String button,
  required String pesos,
  required String save,
}) async {
  await tester.tap(
    button == 'Record utang'
        ? find.widgetWithText(FilledButton, button)
        : find.widgetWithText(OutlinedButton, button),
  );
  await tester.pumpAndSettle();
  await tester.enterText(fieldLabelled('Amount in pesos'), pesos);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, save));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an empty book invites the first customer', (tester) async {
    await pumpApp(tester);

    expect(find.text('Utang Ledger'), findsOneWidget);
    expect(find.text('The listahan is empty'), findsOneWidget);
    expect(find.text('Counter'), findsOneWidget);
    expect(find.text('Aging'), findsOneWidget);
    expect(find.text('Reminders'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('a customer, an utang and a bayad add up on the page', (
    tester,
  ) async {
    final store = await pumpApp(tester);

    await addCustomer(tester, name: 'Aling Nena', limitPesos: '500');
    expect(find.text('Aling Nena'), findsOneWidget); // the page title
    expect(find.text('Nothing recorded yet.'), findsOneWidget);

    await record(
      tester,
      button: 'Record utang',
      pesos: '120.50',
      save: 'Save utang',
    );
    await record(
      tester,
      button: 'Record bayad',
      pesos: '20.50',
      save: 'Save bayad',
    );

    // Exact centavos, not 100.00000000000001.
    expect(store.book.balanceOf(store.book.customers.single.id), 10000);
    expect(find.text('₱100.00'), findsWidgets);
    expect(find.textContaining('Limit ₱500.00'), findsOneWidget);

    // Back at the counter the list carries the balance and the verdict.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Total utang out'), findsOneWidget);
    expect(find.text('₱100.00'), findsWidgets);
    expect(find.text('YES'), findsWidgets);
  });

  testWidgets('a sale over the limit answers NO and names the room left', (
    tester,
  ) async {
    final store = await pumpApp(tester);

    await addCustomer(tester, name: 'Boyet', limitPesos: '500');
    await record(
      tester,
      button: 'Record utang',
      pesos: '400',
      save: 'Save utang',
    );

    // Check a ₱200 sale on top of ₱400 against a ₱500 limit.
    await tester.enterText(fieldLabelled('New utang amount'), '200');
    await tester.pumpAndSettle();
    expect(find.text('NO'), findsWidgets);
    expect(
      find.textContaining('goes ₱100.00 over the ₱500.00 limit'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Most you can add now: ₱100.00'),
      findsOneWidget,
    );

    // It is advice, not a lock: the owner can still write the line.
    await record(
      tester,
      button: 'Record utang',
      pesos: '200',
      save: 'Save utang anyway',
    );
    expect(store.book.balanceOf(store.book.customers.single.id), 60000);
  });

  testWidgets('the reminder is written for the owner to send, never sent', (
    tester,
  ) async {
    final store = await pumpApp(tester);
    await store.updateSettings(
      const Settings(storeName: 'Nena Store', gcashNumber: '0917 123 4567'),
    );
    await tester.pumpAndSettle();

    await addCustomer(tester, name: 'Boyet', phone: '09171234567');
    await record(
      tester,
      button: 'Record utang',
      pesos: '350',
      save: 'Save utang',
    );

    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Write a reminder'));
    await tester.pumpAndSettle();

    expect(find.text('Reminder for Boyet'), findsOneWidget);
    expect(find.text('Owes ₱350.00'), findsOneWidget);
    expect(
      find.textContaining('This app sends nothing and does not connect'),
      findsOneWidget,
    );
    final message = tester.widget<TextField>(
      fieldLabelled('Message (you can edit it)'),
    );
    expect(message.controller!.text, contains('Magandang araw po, Boyet.'));
    expect(message.controller!.text, contains('₱350.00'));
    expect(message.controller!.text, contains('09171234567'));

    // English rewrites the same balance.
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(message.controller!.text, contains('Good day, Boyet.'));

    await tester.tap(
      find.widgetWithText(FilledButton, 'Mark as reminded today'),
    );
    await tester.pumpAndSettle();
    expect(store.book.customers.single.lastRemindedAt, today);
  });

  testWidgets('the settings tab owns the credit rules and names the DPA', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('your own rules for your own counter'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('Privacy'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Data Privacy Act of 2012 (Republic Act No. 10173)'),
      findsOneWidget,
    );
  });
}
