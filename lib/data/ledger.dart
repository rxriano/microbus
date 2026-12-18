// Income and expense records, with the hooks cloud sync needs.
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

EntryKind kindFromName(Object? n) => EntryKind.values
    .firstWhere((k) => k.name == n, orElse: () => EntryKind.other);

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

// Entries made before cloud sync have no updatedAt: their id starts with the
// moment they were made (microseconds), so use that.
int _createdFromId(String id) {
  final us = int.tryParse(id.split('_').first);
  return us == null ? DateTime.now().millisecondsSinceEpoch : us ~/ 1000;
}

class Entry {
  final String id;
  String owner; // 'guest' or the account id
  String day; // yyyy-MM-dd
  EntryKind kind;
  int amount;
  String note;
  // Deleting only marks the entry, so the deletion reaches the other phones.
  bool deleted;
  int updatedAt; // millis; when two phones changed it, the newer one wins
  bool dirty; // changed on this phone and not yet confirmed by the cloud

  Entry({
    required this.id,
    required this.day,
    required this.kind,
    required this.amount,
    this.note = '',
    this.owner = 'guest',
    this.deleted = false,
    int? updatedAt,
    this.dirty = true,
  }) : updatedAt = updatedAt ?? _createdFromId(id);

  Map<String, dynamic> toJson() => {
        'id': id,
        'owner': owner,
        'day': day,
        'kind': kind.name,
        'amount': amount,
        'note': note,
        'deleted': deleted,
        'updatedAt': updatedAt,
        'dirty': dirty,
      };

  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
        id: j['id'] as String,
        day: j['day'] as String,
        kind: kindFromName(j['kind']),
        amount: (j['amount'] as num).toInt(),
        note: (j['note'] as String?) ?? '',
        owner: (j['owner'] as String?) ?? 'guest',
        deleted: j['deleted'] == true,
        updatedAt: (j['updatedAt'] as num?)?.toInt(),
        dirty: (j['dirty'] as bool?) ?? true,
      );
}

int sumIncome(Iterable<Entry> es) =>
    es.where((e) => e.kind.isIncome).fold(0, (t, e) => t + e.amount);

int sumExpense(Iterable<Entry> es) =>
    es.where((e) => !e.kind.isIncome).fold(0, (t, e) => t + e.amount);

// Income and expenses by day. Kept on the phone (SharedPreferences) and, for a
// signed-in account, copied to the cloud by CloudSync (cloud_sync.dart).
class Ledger extends ChangeNotifier {
  final SharedPreferences prefs;
  final List<Entry> entries = [];
  int _seq = 0;

  // Whose records the screens show: 'guest' or the signed-in account id.
  String owner = 'guest';

  // Set by CloudSync: called after the person adds, edits or deletes an entry.
  void Function(Entry e)? onEntryChanged;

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

  void _touch(Entry e) {
    e.updatedAt = DateTime.now().millisecondsSinceEpoch;
    e.dirty = true;
  }

  void setOwner(String o) {
    if (o == owner) return;
    owner = o;
    notifyListeners();
  }

  // Records made as a guest on this phone.
  int get guestCount =>
      entries.where((e) => e.owner == 'guest' && !e.deleted).length;
  bool get hasGuestData => guestCount > 0;

  // Moves every record of [from] to [to] (guest data -> the account).
  void moveOwner(String from, String to) {
    entries.removeWhere((e) => e.owner == from && e.deleted);
    var moved = false;
    for (final e in entries) {
      if (e.owner == from) {
        e.owner = to;
        _touch(e); // so it is uploaded to the account
        moved = true;
      }
    }
    if (moved) {
      _save();
      notifyListeners();
    }
  }

  bool _mine(Entry e) => e.owner == owner && !e.deleted;

  List<Entry> forDay(String day) =>
      entries.where((e) => _mine(e) && e.day == day).toList();

  List<Entry> forMonth(int year, int month) {
    final prefix =
        '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-';
    return entries.where((e) => _mine(e) && e.day.startsWith(prefix)).toList();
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
    final e = Entry(
        id: _newId(),
        owner: owner,
        day: day,
        kind: kind,
        amount: amount,
        note: note,
        updatedAt: DateTime.now().millisecondsSinceEpoch);
    entries.add(e);
    _save();
    notifyListeners();
    onEntryChanged?.call(e);
  }

  void update(Entry e, {EntryKind? kind, int? amount, String? note}) {
    e.kind = kind ?? e.kind;
    e.amount = amount ?? e.amount;
    e.note = note ?? e.note;
    _touch(e);
    _save();
    notifyListeners();
    onEntryChanged?.call(e);
  }

  void remove(Entry e) {
    e.deleted = true;
    _touch(e);
    _save();
    notifyListeners();
    onEntryChanged?.call(e);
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

  // ---- cloud sync helpers ----------------------------------------------------

  List<Entry> dirtyFor(String uid) =>
      entries.where((e) => e.owner == uid && e.dirty).toList();

  // The cloud confirmed these (id -> the updatedAt that was sent). An entry
  // edited again meanwhile stays dirty.
  void markClean(Map<String, int> sent) {
    for (final e in entries) {
      final at = sent[e.id];
      if (at != null && at == e.updatedAt) e.dirty = false;
    }
    _save();
  }

  // How far this phone has read the account's cloud entries (microseconds).
  int pullCursor(String uid) => prefs.getInt('ledger_cursor:$uid') ?? 0;
  void setPullCursor(String uid, int v) =>
      prefs.setInt('ledger_cursor:$uid', v);

  // Entries that changed in the cloud (id, data). The newer version wins.
  void applyRemote(String uid, List<(String, Map<String, dynamic>)> docs) {
    var changed = false;
    for (final (id, d) in docs) {
      final at = (d['updatedAt'] as num?)?.toInt() ?? 0;
      final gone = d['deleted'] == true;
      final i = entries.indexWhere((x) => x.id == id);
      if (i < 0) {
        if (gone) continue; // never seen here, nothing to remove
        entries.add(Entry(
          id: id,
          owner: uid,
          day: (d['day'] as String?) ?? dayKey(DateTime.now()),
          kind: kindFromName(d['kind']),
          amount: (d['amount'] as num?)?.toInt() ?? 0,
          note: (d['note'] as String?) ?? '',
          updatedAt: at,
          dirty: false,
        ));
        changed = true;
      } else {
        final cur = entries[i];
        if (cur.owner != uid || at <= cur.updatedAt) continue;
        cur.day = (d['day'] as String?) ?? cur.day;
        cur.kind = kindFromName(d['kind']);
        cur.amount = (d['amount'] as num?)?.toInt() ?? cur.amount;
        cur.note = (d['note'] as String?) ?? '';
        cur.deleted = gone;
        cur.updatedAt = at;
        cur.dirty = false;
        changed = true;
      }
    }
    if (changed) {
      _save();
      notifyListeners();
    }
  }

  // Account deletion: forget everything of this account on the phone.
  void purgeOwner(String uid) {
    entries.removeWhere((e) => e.owner == uid);
    prefs.remove('ledger_cursor:$uid');
    _save();
    notifyListeners();
  }
}
