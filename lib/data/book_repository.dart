import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/ledger.dart';

/// Reads and writes the whole book to the phone's own storage.
///
/// One JSON document under one key. A sari-sari listahan is a few hundred
/// lines, so a database engine would add moving parts and nothing else.
///
/// There is no server and no sync. Nothing in this class opens a socket.
class BookRepository {
  BookRepository(SharedPreferences prefs) : _prefs = prefs;

  /// For a phone that would not hand over its storage at all. The app still
  /// runs and still adds up; it just cannot keep anything, and says so.
  BookRepository.unavailable() : _prefs = null;

  /// Versioned, so a future format change can migrate instead of guessing.
  static const String storageKey = 'utang.book.v1';

  /// Where a book that could not be read is parked, untouched.
  static const String damagedKey = 'utang.book.v1.damaged';

  final SharedPreferences? _prefs;

  bool get isPersistent => _prefs != null;

  /// True when [load] found stored text it could not read. The text is kept
  /// under [damagedKey] so starting a fresh book does not destroy it.
  bool get loadFailed => _loadFailed;
  bool _loadFailed = false;

  Book load() {
    final raw = _prefs?.getString(storageKey);
    if (raw == null || raw.isEmpty) return Book.empty;
    try {
      return Book.fromJson(jsonDecode(raw));
    } on FormatException {
      _loadFailed = true;
      _prefs?.setString(damagedKey, raw);
      return Book.empty;
    }
  }

  /// Writes the book. Returns false if the platform refused to store it.
  Future<bool> save(Book book) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    return prefs.setString(storageKey, jsonEncode(book.toJson()));
  }

  /// Forgets everything, including any parked damaged copy.
  Future<void> clear() async {
    await _prefs?.remove(storageKey);
    await _prefs?.remove(damagedKey);
    _loadFailed = false;
  }
}
