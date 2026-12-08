import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 'yyyy-MM-dd' key used to group entries by day.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime parseDayKey(String k) {
  final p = k.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

enum EntryKind { trip, income, fuel, maintenance, other }

extension EntryKindX on EntryKind {
  String get label {
    switch (this) {
      case EntryKind.trip:
        return 'رحلة';
      case EntryKind.income:
        return 'دخل يدوي';
      case EntryKind.fuel:
        return 'بنزين';
      case EntryKind.maintenance:
        return 'صيانة';
      case EntryKind.other:
        return 'مصروف تاني';
    }
  }

  // Trips and manual income add to the day; everything else is an expense.
  bool get isIncome => this == EntryKind.trip || this == EntryKind.income;
}

class Entry {
  final String id;
  String owner; // 'guest' or the account id
  String day; // yyyy-MM-dd
  EntryKind kind;
  int amount;
  String note;

  Entry({
    required this.id,
    required this.day,
    required this.kind,
    required this.amount,
    this.note = '',
    this.owner = 'guest',
  });

  Map<String, dynamic> toJson() =>
      {
        'id': id,
        'owner': owner,
        'day': day,
        'kind': kind.name,
        'amount': amount,
        'note': note,
      };

  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
        id: j['id'] as String,
        day: j['day'] as String,
        kind: EntryKind.values.firstWhere((k) => k.name == j['kind'],
            orElse: () => EntryKind.other),
        amount: (j['amount'] as num).toInt(),
        note: (j['note'] as String?) ?? '',
        owner: (j['owner'] as String?) ?? 'guest',
      );
}

int sumIncome(Iterable<Entry> es) =>
    es.where((e) => e.kind.isIncome).fold(0, (t, e) => t + e.amount);

int sumExpense(Iterable<Entry> es) =>
    es.where((e) => !e.kind.isIncome).fold(0, (t, e) => t + e.amount);

// Income and expenses by day, stored on the phone (SharedPreferences) for now.
class Ledger extends ChangeNotifier {
  final SharedPreferences prefs;
  final List<Entry> entries = [];
  int _seq = 0;

  // Whose records the screens show: 'guest' or the signed-in account id.
  String owner = 'guest';

  Ledger(this.prefs) {
    _load();
  }

  void _load() {
    final raw = prefs.getString('ledger');
    if (raw == null) return;
    try {
      for (final e in jsonDecode(raw) as List) {
        entries.add(Entry.fromJson(e as Map<String, dynamic>));
      }
    } catch (_) {
      entries.clear();
    }
  }

  void _save() {
    prefs.setString('ledger', jsonEncode([for (final e in entries) e.toJson()]));
  }

  String _newId() => '${DateTime.now().microsecondsSinceEpoch}_${_seq++}';

  void setOwner(String o) {
    if (o == owner) return;
    owner = o;
    notifyListeners();
  }

  // Moves every record of [from] to [to] (guest data -> the account).
  void moveOwner(String from, String to) {
    var moved = false;
    for (final e in entries) {
      if (e.owner == from) {
        e.owner = to;
        moved = true;
      }
    }
    if (moved) {
      _save();
      notifyListeners();
    }
  }

  List<Entry> forDay(String day) =>
      entries.where((e) => e.owner == owner && e.day == day).toList();

  List<Entry> forMonth(int year, int month) {
    final prefix =
        '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-';
    return entries
        .where((e) => e.owner == owner && e.day.startsWith(prefix))
        .toList();
  }

  // Net (income - expenses) for every day of the month that has entries.
  Map<int, int> netByDay(int year, int month) {
    final m = <int, int>{};
    for (final e in forMonth(year, month)) {
      final d = int.parse(e.day.substring(8, 10));
      m[d] = (m[d] ?? 0) + (e.kind.isIncome ? e.amount : -e.amount);
    }
    return m;
  }

  void add(String day, EntryKind kind, int amount, String note) {
    entries.add(Entry(
        id: _newId(),
        owner: owner,
        day: day,
        kind: kind,
        amount: amount,
        note: note));
    _save();
    notifyListeners();
  }

  void update(Entry e, {EntryKind? kind, int? amount, String? note}) {
    e.kind = kind ?? e.kind;
    e.amount = amount ?? e.amount;
    e.note = note ?? e.note;
    _save();
    notifyListeners();
  }

  void remove(Entry e) {
    entries.removeWhere((x) => x.id == e.id);
    _save();
    notifyListeners();
  }

  // Called by TripState when a trip ends: one entry per trip, dated today.
  void addTrip({
    required int income,
    required int passengers,
    required String title,
    String extra = '',
  }) {
    add(dayKey(DateTime.now()), EntryKind.trip, income,
        '$title · $passengers راكب$extra');
  }
}
