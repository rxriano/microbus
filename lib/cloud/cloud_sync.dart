// Keeps settings, photo and records in Firestore (the newest change wins).
import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:microbus/data/app_store.dart';
import 'package:microbus/data/ledger.dart';

// Keeps the signed-in account's data in Firestore:
//   users/{uid}/data/settings = {json, updatedAt}   lines, fares, plate, phones
//   users/{uid}/data/photo    = {b64, updatedAt}    the cropped profile picture
//   users/{uid}/entries/{id}  = {day, kind, amount, note, deleted, updatedAt,
//                                serverTs}          one per trip / expense
// Newest change wins: each side remembers when something last changed, and
// the newer version is kept when the phone and the cloud are compared.
// Dark mode is not synced: it is a choice per phone.
class CloudSync {
  final AppStore store;
  final Ledger ledger;

  CloudSync(this.store, this.ledger) {
    store.onSettingsChanged = _settingsSoon;
    store.onPhotoChanged = _photoSoon;
    ledger.onEntryChanged = _entryChanged;
  }

  final _db = FirebaseFirestore.instance;
  Timer? _settingsTimer;
  Timer? _photoTimer;
  String? _uid; // the account being synced (null = nobody signed in)

  DocumentReference<Map<String, dynamic>> _doc(String uid, String name) =>
      _db.collection('users').doc(uid).collection('data').doc(name);

  CollectionReference<Map<String, dynamic>> _entries(String uid) =>
      _db.collection('users').doc(uid).collection('entries');

  // Compare with the cloud: after sign-in, sign-up and at app start.
  // Never throws: offline, the phone keeps its own copy until next time.
  Future<void> sync(String uid) async {
    _uid = uid;
    await Future.wait([_syncSettings(uid), _syncPhoto(uid), _syncEntries(uid)]);
  }

  // ---- settings ------------------------------------------------------------

  Future<void> _syncSettings(String uid) async {
    try {
      // From the server on purpose: an old cached copy could make us
      // overwrite something newer that another phone saved.
      final snap = await _doc(uid, 'settings')
          .get(const GetOptions(source: Source.server));
      if (store.owner != uid) return; // signed out / switched meanwhile
      final data = snap.data();
      final cloudTs = (data?['updatedAt'] as num?)?.toInt() ?? 0;
      final json = data?['json'] as String?;
      if (json != null && cloudTs > store.settingsTs) {
        store.applyCloudSettings(json, cloudTs); // the other phone is newer
      } else if (json == null || store.settingsTs > cloudTs) {
        await _pushSettings(uid); // this phone is newer (or first upload)
      }
    } catch (_) {}
  }

  Future<void> _pushSettings(String uid) {
    final ts = store.settingsTs > 0 ? store.settingsTs : store.stampSettings();
    return _doc(uid, 'settings')
        .set({'json': store.settingsJson(), 'updatedAt': ts});
  }

  // Wait a little after the last edit so a burst of changes is one write.
  void _settingsSoon() {
    final uid = _uid;
    if (uid == null || store.owner != uid) return;
    _settingsTimer?.cancel();
    _settingsTimer = Timer(const Duration(seconds: 3), () {
      _settingsTimer = null;
      _pushSettings(uid).catchError((Object _) {});
    });
  }

  // ---- photo ---------------------------------------------------------------

  Future<void> _syncPhoto(String uid) async {
    try {
      final snap = await _doc(uid, 'photo')
          .get(const GetOptions(source: Source.server));
      if (store.owner != uid) return;
      final data = snap.data();
      final cloudTs = (data?['updatedAt'] as num?)?.toInt() ?? 0;
      final b64 = data?['b64'] as String?;
      if (b64 != null && cloudTs > store.photoTs) {
        store.applyCloudPhoto(b64, cloudTs);
      } else if (b64 == null
          ? store.photoB64.isNotEmpty
          : store.photoTs > cloudTs) {
        await _pushPhoto(uid);
      }
    } catch (_) {}
  }

  Future<void> _pushPhoto(String uid) {
    final ts = store.photoTs > 0 ? store.photoTs : store.stampPhoto();
    return _doc(uid, 'photo').set({'b64': store.photoB64, 'updatedAt': ts});
  }

  void _photoSoon() {
    final uid = _uid;
    if (uid == null || store.owner != uid) return;
    _photoTimer?.cancel();
    _photoTimer = Timer(const Duration(seconds: 2), () {
      _photoTimer = null;
      _pushPhoto(uid).catchError((Object _) {});
    });
  }

  // ---- trips and expenses ----------------------------------------------------

  static const _page = 400;

  Future<void> _syncEntries(String uid) async {
    try {
      await _pullEntries(uid);
      if (ledger.owner != uid) return;
      await _pushEntries(uid);
    } catch (_) {}
  }

  // Reads only what changed in the cloud since the last time (serverTs is set
  // by the server, so a wrong clock on a phone can't hide a change).
  Future<void> _pullEntries(String uid) async {
    var cursor = ledger.pullCursor(uid);
    DocumentSnapshot<Map<String, dynamic>>? last;
    while (true) {
      var q = _entries(uid)
          .where('serverTs',
              isGreaterThan: Timestamp.fromMicrosecondsSinceEpoch(cursor))
          .orderBy('serverTs')
          .limit(_page);
      if (last != null) q = q.startAfterDocument(last);
      final snap = await q.get(const GetOptions(source: Source.server));
      if (ledger.owner != uid) return;
      if (snap.docs.isEmpty) break;
      ledger.applyRemote(uid, [for (final d in snap.docs) (d.id, d.data())]);
      final lastDoc = snap.docs.last;
      last = lastDoc;
      final ts = lastDoc.data()['serverTs'];
      if (ts is Timestamp) {
        cursor = ts.microsecondsSinceEpoch;
        ledger.setPullCursor(uid, cursor);
      }
      if (snap.docs.length < _page) break;
    }
  }

  Future<void> _pushEntries(String uid) async {
    final dirty = ledger.dirtyFor(uid);
    for (var i = 0; i < dirty.length; i += _page) {
      await _pushBatch(uid, dirty.sublist(i, math.min(i + _page, dirty.length)));
    }
  }

  Future<void> _pushBatch(String uid, List<Entry> es) async {
    final batch = _db.batch();
    final sent = <String, int>{};
    for (final e in es) {
      batch.set(_entries(uid).doc(e.id), {
        'day': e.day,
        'kind': e.kind.name,
        'amount': e.amount,
        'note': e.note,
        'deleted': e.deleted,
        'updatedAt': e.updatedAt,
        'serverTs': FieldValue.serverTimestamp(),
      });
      sent[e.id] = e.updatedAt;
    }
    // Offline this waits; the entries stay "dirty" and go again next start.
    await batch.commit();
    ledger.markClean(sent);
  }

  void _entryChanged(Entry e) {
    final uid = _uid;
    if (uid == null || e.owner != uid) return;
    _pushBatch(uid, [e]).catchError((Object _) {});
  }

  // ---- leaving -----------------------------------------------------------------

  // Before signing out: send what is still waiting, then stop syncing.
  Future<void> flush() async {
    final uid = _uid;
    if (uid == null) return;
    final pending = <Future<void>>[];
    if (_settingsTimer?.isActive ?? false) pending.add(_pushSettings(uid));
    if (_photoTimer?.isActive ?? false) pending.add(_pushPhoto(uid));
    pending.add(_pushEntries(uid));
    _settingsTimer?.cancel();
    _photoTimer?.cancel();
    _settingsTimer = null;
    _photoTimer = null;
    try {
      await Future.wait(pending).timeout(const Duration(seconds: 4));
    } catch (_) {}
    _uid = null;
  }

  // Stop syncing without sending anything (the account is being deleted).
  void cancel() {
    _settingsTimer?.cancel();
    _photoTimer?.cancel();
    _settingsTimer = null;
    _photoTimer = null;
    _uid = null;
  }

  // Account deletion: everything under users/{uid}. The profile document and
  // the username are removed by AuthController.
  Future<void> deleteCloudData(String uid) async {
    while (true) {
      final snap = await _entries(uid)
          .limit(_page)
          .get(const GetOptions(source: Source.server));
      if (snap.docs.isEmpty) break;
      final batch = _db.batch();
      for (final d in snap.docs) {
        batch.delete(d.reference);
      }
      await batch.commit();
      if (snap.docs.length < _page) break;
    }
    await _doc(uid, 'settings').delete();
    await _doc(uid, 'photo').delete();
  }
}
