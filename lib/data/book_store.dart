import 'package:flutter/foundation.dart';

import '../domain/aging.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import 'book_repository.dart';

/// Holds the one book the app is showing and writes every change straight to
/// the phone.
///
/// All the arithmetic lives in `lib/domain/`; this class only decides when to
/// save, where ids come from and what "today" is.
class BookStore extends ChangeNotifier {
  BookStore(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      _book = _repository.load();

  final BookRepository _repository;
  final DateTime Function() _clock;

  Book _book;
  Book get book => _book;

  /// The day every screen ages the book against.
  DateTime get today => _clock();

  /// Set when the last write could not be stored, so the UI can say so instead
  /// of pretending the line is safe.
  String? get saveError => _saveError;
  String? _saveError;

  /// The stored book could not be read when the app opened.
  bool get loadFailed => _repository.loadFailed;

  int _sequence = 0;

  /// Ids only have to be unique inside one phone's book, so the clock plus a
  /// counter is enough.
  String _newId(String prefix) {
    _sequence++;
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    return '$prefix-$stamp-$_sequence';
  }

  Future<void> _commit(Book next) async {
    _book = next;
    notifyListeners();
    final ok = await _repository.save(next);
    final error = ok ? null : 'This phone would not store the last change.';
    if (error != _saveError) {
      _saveError = error;
      notifyListeners();
    }
  }

  /// Adds a customer. Returns null if the name is empty or already has a
  /// page — two pages for one person is how a listahan loses track.
  Future<Customer?> addCustomer({
    required String name,
    String phone = '',
    int limit = 0,
  }) async {
    final clean = name.trim();
    if (clean.isEmpty || _book.customerByName(clean) != null) return null;
    final customer = Customer(
      id: _newId('c'),
      name: clean,
      phone: phone.trim(),
      limit: limit.clamp(0, maxAmount),
    );
    await _commit(_book.withCustomer(customer));
    return customer;
  }

  /// Saves an edited customer. Refuses an empty name or a name that would
  /// collide with another customer's page.
  Future<bool> updateCustomer(Customer customer) async {
    final clean = customer.name.trim();
    final sameName = _book.customerByName(clean);
    if (clean.isEmpty || _book.customerById(customer.id) == null) return false;
    if (sameName != null && sameName.id != customer.id) return false;
    await _commit(_book.withCustomer(customer.copyWith(name: clean)));
    return true;
  }

  /// Writes one line. This is the only door into the book for utang and
  /// bayad, and it refuses a zero, negative or oversized amount and a date in
  /// the future.
  Future<Entry?> addEntry({
    required String customerId,
    required EntryKind kind,
    required int amount,
    DateTime? at,
    String note = '',
  }) async {
    final now = _clock();
    final when = at ?? now;
    if (amount <= 0 || amount > maxAmount) return null;
    if (_book.customerById(customerId) == null) return null;
    if (when.isAfter(now)) return null;
    final entry = Entry(
      id: _newId('e'),
      customerId: customerId,
      kind: kind,
      amount: amount,
      at: when,
      note: note.trim(),
    );
    await _commit(_book.withEntry(entry));
    return entry;
  }

  /// Gives up on everything a customer still owes: one write-off line for the
  /// whole balance, and the customer goes on hold so the next utang is a
  /// decision, not a habit. Returns null if nothing is owed.
  Future<Entry?> writeOffBalance(String customerId, {String note = ''}) async {
    final customer = _book.customerById(customerId);
    if (customer == null) return null;
    final owed = standingOf(_book, customer).balance;
    if (owed <= 0) return null;
    final entry = Entry(
      id: _newId('e'),
      customerId: customerId,
      kind: EntryKind.writeOff,
      // A balance above the per-line cap is written off up to the cap; the
      // rest stays visible on the page rather than being silently dropped.
      amount: owed > maxAmount ? maxAmount : owed,
      at: _clock(),
      note: note.trim(),
    );
    await _commit(
      _book.withEntry(entry).withCustomer(customer.copyWith(onHold: true)),
    );
    return entry;
  }

  Future<void> deleteEntry(String entryId) =>
      _commit(_book.withoutEntry(entryId));

  /// Puts back a line that was just deleted ("Undo").
  Future<void> restoreEntry(Entry entry) async {
    if (_book.customerById(entry.customerId) == null) return;
    if (_book.entries.any((e) => e.id == entry.id)) return;
    await _commit(_book.withEntry(entry));
  }

  Future<void> deleteCustomer(String customerId) =>
      _commit(_book.withoutCustomer(customerId));

  /// Notes that the owner sent this customer a reminder today.
  Future<void> markReminded(String customerId) async {
    final customer = _book.customerById(customerId);
    if (customer == null) return;
    await _commit(
      _book.withCustomer(customer.copyWith(lastRemindedAt: _clock())),
    );
  }

  Future<void> updateSettings(Settings settings) =>
      _commit(_book.copyWith(settings: settings.normalized()));

  /// Empties the book on this phone. There is no copy anywhere else, so the
  /// caller must confirm first.
  Future<void> deleteEverything() async {
    await _repository.clear();
    _book = Book.empty;
    _saveError = null;
    notifyListeners();
  }
}
