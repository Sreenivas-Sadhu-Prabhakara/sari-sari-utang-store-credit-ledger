/// The book: customers, the lines written against them, and the store's own
/// credit policy.
///
/// Everything is immutable. A change returns a new [Book]; the data layer
/// decides when to save it. The storage format is the JSON these classes
/// write, one document for the whole book.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'money.dart';

/// What one line in the book is.
enum EntryKind {
  /// Goods taken on credit. Raises the balance.
  utang('utang', 'Utang'),

  /// Money received. Lowers the balance.
  bayad('bayad', 'Bayad'),

  /// Debt the store has given up on. Lowers the balance like a payment but is
  /// reported separately, so bad debt is counted instead of quietly vanishing.
  writeOff('write_off', 'Written off');

  const EntryKind(this.code, this.label);

  /// The value stored in the JSON document and the CSV export.
  final String code;
  final String label;

  static EntryKind? fromCode(Object? code) {
    for (final kind in values) {
      if (kind.code == code) return kind;
    }
    return null;
  }
}

class Customer {
  const Customer({
    required this.id,
    required this.name,
    this.phone = '',
    this.limit = 0,
    this.onHold = false,
    this.lastRemindedAt,
  });

  final String id;
  final String name;

  /// Mobile number, as typed. Optional.
  final String phone;

  /// This customer's own credit limit in centavos. Zero means "use the store
  /// default" from [Settings.defaultLimit].
  final int limit;

  /// No new utang until the owner lifts it. Set by hand, or by a write-off.
  final bool onHold;

  /// When the owner last marked a reminder as sent.
  final DateTime? lastRemindedAt;

  Customer copyWith({
    String? name,
    String? phone,
    int? limit,
    bool? onHold,
    DateTime? lastRemindedAt,
  }) => Customer(
    id: id,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    limit: limit ?? this.limit,
    onHold: onHold ?? this.onHold,
    lastRemindedAt: lastRemindedAt ?? this.lastRemindedAt,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'name': name,
    'phone': phone,
    'limit': limit,
    'onHold': onHold,
    if (lastRemindedAt != null)
      'lastRemindedAt': lastRemindedAt!.toIso8601String(),
  };

  static Customer fromJson(Object? json) {
    if (json is! Map) throw const FormatException('customer is not an object');
    final id = json['id'];
    final name = json['name'];
    if (id is! String || id.isEmpty || name is! String) {
      throw const FormatException('customer needs an id and a name');
    }
    final reminded = json['lastRemindedAt'];
    return Customer(
      id: id,
      name: name,
      phone: json['phone'] is String ? json['phone'] as String : '',
      limit: _amount(json['limit']),
      onHold: json['onHold'] == true,
      lastRemindedAt: reminded is String ? DateTime.tryParse(reminded) : null,
    );
  }
}

class Entry {
  const Entry({
    required this.id,
    required this.customerId,
    required this.kind,
    required this.amount,
    required this.at,
    this.note = '',
  });

  final String id;
  final String customerId;
  final EntryKind kind;

  /// Always positive centavos; [kind] says which way it moves the balance.
  final int amount;

  /// The day the goods were taken or the money was received.
  final DateTime at;
  final String note;

  /// What this line does to the balance.
  int get signed => kind == EntryKind.utang ? amount : -amount;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'customerId': customerId,
    'kind': kind.code,
    'amount': amount,
    'at': at.toIso8601String(),
    'note': note,
  };

  static Entry fromJson(Object? json) {
    if (json is! Map) throw const FormatException('entry is not an object');
    final id = json['id'];
    final customerId = json['customerId'];
    final kind = EntryKind.fromCode(json['kind']);
    final amount = json['amount'];
    final at = json['at'] is String
        ? DateTime.tryParse(json['at'] as String)
        : null;
    if (id is! String ||
        customerId is! String ||
        kind == null ||
        amount is! int ||
        amount <= 0 ||
        amount > maxAmount ||
        at == null) {
      throw const FormatException('entry is missing a field or out of range');
    }
    return Entry(
      id: id,
      customerId: customerId,
      kind: kind,
      amount: amount,
      at: at,
      note: json['note'] is String ? json['note'] as String : '',
    );
  }
}

/// The store's own credit policy and its GCash details.
///
/// None of these numbers come from a regulation. They are the owner's rules
/// for their own counter, and every one is editable in settings.
class Settings {
  const Settings({
    this.storeName = '',
    this.gcashNumber = '',
    this.gcashName = '',
    this.defaultLimit = 50000,
    this.termsDays = 15,
    this.stopDays = 30,
    this.nearLimitPercent = 80,
    this.reminderGapDays = 3,
  });

  final String storeName;

  /// The store's own GCash number, printed in reminders so customers know
  /// where to pay. The app never contacts GCash.
  final String gcashNumber;

  /// The name the GCash account shows, so the customer can check it.
  final String gcashName;

  /// Limit for customers who have none of their own. Zero = no limit set.
  final int defaultLimit;

  /// Utang older than this many days is overdue ("careful").
  final int termsDays;

  /// Utang older than this many days stops new credit ("no").
  final int stopDays;

  /// At or above this share of the limit a customer is flagged as near it.
  final int nearLimitPercent;

  /// Do not suggest reminding the same customer again within this many days.
  final int reminderGapDays;

  Settings copyWith({
    String? storeName,
    String? gcashNumber,
    String? gcashName,
    int? defaultLimit,
    int? termsDays,
    int? stopDays,
    int? nearLimitPercent,
    int? reminderGapDays,
  }) => Settings(
    storeName: storeName ?? this.storeName,
    gcashNumber: gcashNumber ?? this.gcashNumber,
    gcashName: gcashName ?? this.gcashName,
    defaultLimit: defaultLimit ?? this.defaultLimit,
    termsDays: termsDays ?? this.termsDays,
    stopDays: stopDays ?? this.stopDays,
    nearLimitPercent: nearLimitPercent ?? this.nearLimitPercent,
    reminderGapDays: reminderGapDays ?? this.reminderGapDays,
  ).normalized();

  /// Pulls every number into a range the rules can work with. The stop line
  /// can never sit before the overdue line.
  Settings normalized() {
    final terms = termsDays.clamp(1, 365);
    return Settings(
      storeName: storeName.trim(),
      gcashNumber: gcashNumber.trim(),
      gcashName: gcashName.trim(),
      defaultLimit: defaultLimit.clamp(0, maxAmount),
      termsDays: terms,
      stopDays: stopDays.clamp(terms, 730),
      nearLimitPercent: nearLimitPercent.clamp(1, 100),
      reminderGapDays: reminderGapDays.clamp(1, 90),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'storeName': storeName,
    'gcashNumber': gcashNumber,
    'gcashName': gcashName,
    'defaultLimit': defaultLimit,
    'termsDays': termsDays,
    'stopDays': stopDays,
    'nearLimitPercent': nearLimitPercent,
    'reminderGapDays': reminderGapDays,
  };

  static Settings fromJson(Object? json) {
    if (json is! Map) return const Settings();
    const d = Settings();
    String text(String key) => json[key] is String ? json[key] as String : '';
    int number(String key, int fallback) =>
        json[key] is int ? json[key] as int : fallback;
    return Settings(
      storeName: text('storeName'),
      gcashNumber: text('gcashNumber'),
      gcashName: text('gcashName'),
      defaultLimit: number('defaultLimit', d.defaultLimit),
      termsDays: number('termsDays', d.termsDays),
      stopDays: number('stopDays', d.stopDays),
      nearLimitPercent: number('nearLimitPercent', d.nearLimitPercent),
      reminderGapDays: number('reminderGapDays', d.reminderGapDays),
    ).normalized();
  }
}

int _amount(Object? value) =>
    value is int && value >= 0 && value <= maxAmount ? value : 0;

/// Folds case and spacing so "aling nena" and " Aling  Nena" are one page.
String nameKey(String name) =>
    name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

class Book {
  const Book({
    this.settings = const Settings(),
    this.customers = const <Customer>[],
    this.entries = const <Entry>[],
  });

  static const Book empty = Book();

  /// Bumped only when the stored shape changes in a way old code cannot read.
  static const int formatVersion = 1;

  final Settings settings;
  final List<Customer> customers;

  /// In the order they were written, which is not always date order: an old
  /// notebook line can be entered today with its original date.
  final List<Entry> entries;

  Customer? customerById(String id) {
    for (final c in customers) {
      if (c.id == id) return c;
    }
    return null;
  }

  Customer? customerByName(String name) {
    final key = nameKey(name);
    for (final c in customers) {
      if (nameKey(c.name) == key) return c;
    }
    return null;
  }

  /// One customer's lines, oldest date first; lines on the same instant keep
  /// the order they were written in.
  List<Entry> entriesFor(String customerId) {
    final indexed = <(int, Entry)>[
      for (var i = 0; i < entries.length; i++)
        if (entries[i].customerId == customerId) (i, entries[i]),
    ];
    indexed.sort((a, b) {
      final byDate = a.$2.at.compareTo(b.$2.at);
      return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
    });
    return <Entry>[for (final pair in indexed) pair.$2];
  }

  /// Utang minus bayad minus write-offs. Negative means the store is holding
  /// the customer's money.
  int balanceOf(String customerId) {
    var sum = 0;
    for (final e in entries) {
      if (e.customerId == customerId) sum += e.signed;
    }
    return sum;
  }

  /// The limit that applies to [customer]: their own, or the store default.
  /// Zero means no limit has been set anywhere.
  int limitFor(Customer customer) =>
      customer.limit > 0 ? customer.limit : settings.defaultLimit;

  Book copyWith({Settings? settings}) => Book(
    settings: settings ?? this.settings,
    customers: customers,
    entries: entries,
  );

  /// Adds [customer], or replaces the one with the same id.
  Book withCustomer(Customer customer) {
    final found = customers.any((c) => c.id == customer.id);
    final next = <Customer>[
      for (final c in customers)
        if (c.id == customer.id) customer else c,
    ];
    if (!found) next.add(customer);
    return Book(settings: settings, customers: next, entries: entries);
  }

  Book withEntry(Entry entry) => Book(
    settings: settings,
    customers: customers,
    entries: <Entry>[...entries, entry],
  );

  Book withoutEntry(String entryId) => Book(
    settings: settings,
    customers: customers,
    entries: <Entry>[
      for (final e in entries)
        if (e.id != entryId) e,
    ],
  );

  /// Removes a customer and every line written against them. This is the
  /// erasure a customer can ask for: nothing about them stays in the book.
  Book withoutCustomer(String customerId) => Book(
    settings: settings,
    customers: <Customer>[
      for (final c in customers)
        if (c.id != customerId) c,
    ],
    entries: <Entry>[
      for (final e in entries)
        if (e.customerId != customerId) e,
    ],
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'version': formatVersion,
    'settings': settings.toJson(),
    'customers': <Object?>[for (final c in customers) c.toJson()],
    'entries': <Object?>[for (final e in entries) e.toJson()],
  };

  /// Reads a stored book. Throws [FormatException] on anything it does not
  /// fully understand — a half-read book would show wrong balances, which is
  /// worse than saying the file could not be read.
  static Book fromJson(Object? json) {
    if (json is! Map) throw const FormatException('book is not an object');
    final version = json['version'];
    if (version is! int || version > formatVersion) {
      throw const FormatException('book was written by a newer version');
    }
    final customers = json['customers'];
    final entries = json['entries'];
    if (customers is! List || entries is! List) {
      throw const FormatException('book has no customers or entries list');
    }
    final parsedCustomers = <Customer>[
      for (final c in customers) Customer.fromJson(c),
    ];
    final ids = <String>{for (final c in parsedCustomers) c.id};
    if (ids.length != parsedCustomers.length) {
      throw const FormatException('two customers share an id');
    }
    final parsedEntries = <Entry>[for (final e in entries) Entry.fromJson(e)];
    for (final e in parsedEntries) {
      if (!ids.contains(e.customerId)) {
        throw const FormatException('entry belongs to an unknown customer');
      }
    }
    return Book(
      settings: Settings.fromJson(json['settings']),
      customers: parsedCustomers,
      entries: parsedEntries,
    );
  }
}
