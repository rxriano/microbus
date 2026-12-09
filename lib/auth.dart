import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cloud_sync.dart';
import 'ledger.dart';
import 'models.dart';
import 'validators.dart';

enum Role { driver, customer }

enum AuthStatus { loading, signedOut, guest, driver, customer }

const _genericMsg = 'حصلت مشكلة، جرّب تاني';
const _wrongMsg = 'الإيميل (أو اسم المستخدم) أو الباسورد غلط';
const _takenMsg = 'اسم المستخدم ده مستخدم بالفعل';
const _netMsg = 'مفيش اتصال بالنت، اتأكد من النت وجرّب تاني';

// The account's profile. Lives in Firestore at users/{uid}, with a copy on
// the phone so the app opens instantly, even offline.
// The password is handled by Firebase Auth and never touches our data.
class Account {
  final String id; // Firebase uid
  final String email; // lower case
  String username; // lower case, unique (see usernames/{name})
  final String role; // 'driver' | 'customer'
  String first;
  String last;
  String phone;
  final int createdAt;

  Account({
    required this.id,
    required this.email,
    required this.username,
    required this.role,
    required this.first,
    required this.last,
    required this.phone,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'email': email,
        'username': username,
        'role': role,
        'first': first,
        'last': last,
        'phone': phone,
        'createdAt': createdAt,
      };

  factory Account.fromJson(String id, Map<String, dynamic> j) => Account(
        id: id,
        email: (j['email'] as String?) ?? '',
        username: (j['username'] as String?) ?? '',
        role: (j['role'] as String?) ?? 'driver',
        first: (j['first'] as String?) ?? '',
        last: (j['last'] as String?) ?? '',
        phone: (j['phone'] as String?) ?? '',
        createdAt: (j['createdAt'] as num?)?.toInt() ?? 0,
      );
}

bool _isWrongLogin(FirebaseAuthException e) => const {
      'invalid-credential',
      'wrong-password',
      'user-not-found',
      'user-mismatch',
      'invalid-email',
    }.contains(e.code);

// Firebase errors -> what the driver reads.
String _msg(Object e) {
  if (e is FirebaseAuthException) {
    if (_isWrongLogin(e)) return _wrongMsg;
    switch (e.code) {
      case 'email-already-in-use':
        return 'الإيميل ده مسجّل قبل كده';
      case 'weak-password':
        return 'الباسورد ضعيف، خليه 8 حروف على الأقل';
      case 'network-request-failed':
        return _netMsg;
      case 'too-many-requests':
        return 'محاولات كتير، استنى شوية وجرّب تاني';
      case 'user-disabled':
        return 'الحساب ده موقوف';
    }
  }
  if (e is FirebaseException &&
      (e.code == 'unavailable' || e.code == 'deadline-exceeded')) {
    return _netMsg;
  }
  return _genericMsg;
}

// Only used to recognise accounts made on this phone before the cloud.
String _legacyHash(String password, String salt) {
  List<int> d = utf8.encode('$salt:$password');
  for (var i = 0; i < 2000; i++) {
    d = sha256.convert(d).bytes;
  }
  return base64Encode(d);
}

class AuthController extends ChangeNotifier {
  final SharedPreferences prefs;
  final AppStore store;
  final Ledger ledger;
  AuthController(this.prefs, this.store, this.ledger) {
    cloud = CloudSync(store, ledger);
  }

  // Settings, photo and records in the cloud (users/{uid}/...).
  late final CloudSync cloud;

  final _fa = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection('users').doc(uid);
  // usernames/{name} = {uid, email}: one document per taken name. Firestore
  // can't have two documents with the same id, which is what keeps names
  // unique, even when two people pick the same one at the same moment.
  DocumentReference<Map<String, dynamic>> _nameDoc(String name) =>
      _db.collection('usernames').doc(name);

  AuthStatus status = AuthStatus.loading;
  Account? current;

  bool get _guestFlag => prefs.getBool('guest') ?? false;

  // Whose data the app shows: the account id (uid), or 'guest'.
  String get ownerId => current?.id ?? 'guest';
  String get username => current?.username ?? '';

  // Set when someone signs in with a password that breaks today's rules: the
  // trip screen then suggests changing it, once.
  bool weakPasswordNudge = false;
  bool consumeWeakNudge() {
    final v = weakPasswordNudge;
    weakPasswordNudge = false;
    return v;
  }
  String get email => current?.email ?? '';

  String get displayName {
    final a = current;
    if (a == null) return store.driverName;
    final full = '${a.first} ${a.last}'.trim();
    return full.isEmpty ? a.username : full;
  }

  // Set when a guest taps "create account": the auth screen then opens on
  // sign-up with the guest's name and phone already filled in.
  bool openSignUp = false;

  // ---- names ---------------------------------------------------------------

  // Splits "Ahmed Mohamed Ali" into ("Ahmed", "Mohamed Ali").
  static (String, String) splitName(String full) {
    final parts = full.trim().split(RegExp(r'\s+'));
    if (parts.first.isEmpty) return ('', '');
    return (parts.first, parts.skip(1).join(' '));
  }

  // null when [u] is a well-formed username.
  static String? usernameError(String u) {
    if (u.length < 3) return '3 حروف على الأقل';
    if (u.length > 30) return '30 حرف بالكتير';
    if (!RegExp(r'^[a-z0-9._-]+$').hasMatch(u)) {
      return 'حروف إنجليزي صغيرة وأرقام و . _ - بس';
    }
    return null;
  }

  // The username every new account starts with: the part of the email before
  // the @ (abc@gmail.com -> abc). A number is added if it is already taken.
  static String defaultUsername(String email) {
    final local = email.trim().toLowerCase().split('@').first;
    var clean = local.replaceAll(RegExp(r'[^a-z0-9._-]'), '');
    if (clean.length > 25) clean = clean.substring(0, 25);
    if (clean.length < 3) clean = '${clean}user';
    return clean;
  }

  // ---- start ---------------------------------------------------------------

  Future<void> init() async {
    final u = _fa.currentUser; // Firebase keeps the sign-in on the phone
    if (u != null) {
      final cached = _readCache(u.uid);
      if (cached != null) {
        _enter(cached);
        unawaited(_refresh(u.uid)); // pick up changes made on another phone
        return;
      }
      try {
        final acc = await _fetch(u.uid);
        if (acc != null) {
          _enter(acc);
          return;
        }
      } catch (_) {}
      await _fa.signOut(); // no profile we can read: ask to sign in again
    }
    _useOwner('guest');
    status = _guestFlag ? AuthStatus.guest : AuthStatus.signedOut;
    notifyListeners();
  }

  Future<Account?> _fetch(String uid) async {
    final d = await _userDoc(uid).get();
    final data = d.data();
    return data == null ? null : Account.fromJson(uid, data);
  }

  Future<void> _refresh(String uid) async {
    try {
      final acc = await _fetch(uid);
      if (acc == null || current?.id != uid) return;
      current = acc;
      _writeCache(acc);
      notifyListeners();
    } catch (_) {} // offline: keep the cached copy
  }

  Account? _readCache(String uid) {
    final raw = prefs.getString('profile:$uid');
    if (raw == null) return null;
    try {
      return Account.fromJson(uid, jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  void _writeCache(Account a) =>
      prefs.setString('profile:${a.id}', jsonEncode(a.toJson()));

  void _useOwner(String o) {
    store.switchOwner(o);
    ledger.setOwner(o);
  }

  void _enter(Account a) {
    current = a;
    _writeCache(a);
    _useOwner(a.id);
    status = a.role == 'customer' ? AuthStatus.customer : AuthStatus.driver;
    notifyListeners();
    unawaited(cloud.sync(a.id)); // settings + photo, in the background
  }

  // [identifier] is an email (has an @) or a username. null = no such user.
  Future<String?> _emailFor(String identifier) async {
    final t = identifier.trim().toLowerCase();
    if (t.isEmpty) return null;
    if (t.contains('@')) return t;
    final d = await _nameDoc(t).get();
    return d.data()?['email'] as String?;
  }

  // Creates the Firebase user, claims a free username and writes the profile.
  // If anything after the first step fails, the half-made user is deleted.
  Future<Account> _createCloudAccount({
    required String email,
    required String password,
    required String wantedUsername,
    required String role,
    required String first,
    required String last,
    required String phone,
  }) async {
    final cred = await _fa.createUserWithEmailAndPassword(
        email: email, password: password);
    final uid = cred.user!.uid;
    try {
      final base = usernameError(wantedUsername) == null
          ? wantedUsername
          : defaultUsername(email);
      final acc = Account(
        id: uid,
        email: email,
        username: base,
        role: role,
        first: first,
        last: last,
        phone: phone,
        createdAt: DateTime.now().millisecondsSinceEpoch,
      );
      acc.username = await _db.runTransaction<String>((tx) async {
        var name = base;
        var i = 2;
        while ((await tx.get(_nameDoc(name))).exists) {
          name = '$base$i';
          i++;
        }
        tx.set(_nameDoc(name), {'uid': uid, 'email': email});
        tx.set(_userDoc(uid), (acc..username = name).toJson());
        return name;
      });
      unawaited(sendVerification());
      return acc;
    } catch (_) {
      await cred.user?.delete();
      rethrow;
    }
  }

  // ---- sign in / up / out --------------------------------------------------

  // [moveGuest]: add the records made as a guest on this phone to the account.
  Future<String?> signIn(String identifier, String password,
      {bool moveGuest = true}) async {
    try {
      final mail = await _emailFor(identifier);
      User? user;
      if (mail != null) {
        try {
          user = (await _fa.signInWithEmailAndPassword(
                  email: mail, password: password))
              .user;
        } on FirebaseAuthException catch (e) {
          if (!_isWrongLogin(e)) rethrow;
        }
      }
      Account? acc;
      if (user != null) {
        acc = await _fetch(user.uid);
        if (acc == null) {
          await _fa.signOut();
          return _genericMsg;
        }
      } else {
        // Maybe an account that was made on this phone before the cloud.
        acc = await _moveLocalAccountToCloud(identifier, password);
        if (acc == null) return _wrongMsg;
      }
      if (moveGuest) ledger.moveOwner('guest', acc.id);
      weakPasswordNudge = passwordProblem(password) != null;
      _enter(acc);
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  // Accounts from the local-only version: if the password matches, the
  // account is created in the cloud with the same email, password and
  // username, and this phone's records and settings move over to it.
  Future<Account?> _moveLocalAccountToCloud(
      String identifier, String password) async {
    final raw = prefs.getString('accounts');
    if (raw == null) return null;
    final t = identifier.trim().toLowerCase();
    final list = [
      for (final e in jsonDecode(raw) as List) e as Map<String, dynamic>
    ];
    Map<String, dynamic>? old;
    for (final m in list) {
      if (t.contains('@') ? m['email'] == t : m['username'] == t) old = m;
    }
    if (old == null ||
        _legacyHash(password, old['salt'] as String) != old['hash']) {
      return null;
    }
    final Account acc;
    try {
      acc = await _createCloudAccount(
        email: old['email'] as String,
        password: password,
        wantedUsername: (old['username'] as String?) ?? '',
        role: (old['role'] as String?) ?? 'driver',
        first: (old['first'] as String?) ?? '',
        last: (old['last'] as String?) ?? '',
        phone: (old['phone'] as String?) ?? '',
      );
    } on FirebaseAuthException catch (e) {
      // the email already has a cloud account with another password
      if (e.code == 'email-already-in-use') return null;
      rethrow;
    }
    final oldId = old['id'] as String;
    ledger.moveOwner(oldId, acc.id);
    for (final k in ['settings', 'photo']) {
      final v = prefs.getString('$k:$oldId');
      if (v != null) {
        await prefs.setString('$k:${acc.id}', v);
        await prefs.remove('$k:$oldId');
      }
    }
    list.remove(old);
    await prefs.setString('accounts', jsonEncode(list));
    return acc;
  }

  Future<String?> signUp({
    required Role role,
    required String first,
    required String last,
    required String email,
    required String password,
    String phone = '',
  }) async {
    final mailError = emailError(email);
    if (mailError != null) return mailError;
    final weak = passwordProblem(password, username: defaultUsername(email));
    if (weak != null) return weak;
    try {
      final mail = email.trim().toLowerCase();
      final acc = await _createCloudAccount(
        email: mail,
        password: password,
        wantedUsername: defaultUsername(mail),
        role: role.name,
        first: first,
        last: last,
        phone: phone,
      );
      // The guest's records and settings move into the new account.
      ledger.moveOwner('guest', acc.id);
      store.moveGuestTo(acc.id);
      store.driverName = '$first $last'.trim();
      if (phone.isNotEmpty) store.phone = phone;
      store.changed();
      _enter(acc);
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  Future<String?> resetPassword(String identifier) async {
    try {
      final mail = await _emailFor(identifier);
      if (mail == null) return 'مفيش حساب باسم المستخدم ده';
      await _fa.sendPasswordResetEmail(email: mail);
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  // Records made as a guest on this phone (asked about at sign-in).
  int get guestCount => ledger.guestCount;
  bool get hasGuestData => ledger.hasGuestData;

  // ---- email confirmation ----------------------------------------------------

  bool get emailVerified => _fa.currentUser?.emailVerified ?? false;

  Future<String?> sendVerification() async {
    try {
      await _fa.currentUser?.sendEmailVerification();
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  // Asks Firebase again: true once the link in the email was opened.
  Future<bool> refreshVerified() async {
    try {
      await _fa.currentUser?.reload();
    } catch (_) {}
    notifyListeners();
    return emailVerified;
  }

  // ---- delete account --------------------------------------------------------

  // Removes the account everywhere: records, settings, photo, username, profile
  // and the sign-in itself, then this phone's copy. null = done.
  Future<String?> deleteAccount(String password) async {
    final user = _fa.currentUser;
    final a = current;
    if (user == null || a == null) return _genericMsg;
    try {
      // Deleting an account needs a fresh sign-in.
      await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(email: a.email, password: password));
    } on FirebaseAuthException catch (e) {
      return _isWrongLogin(e) ? 'الباسورد غلط' : _msg(e);
    } catch (e) {
      return _msg(e);
    }
    try {
      cloud.cancel();
      await cloud.deleteCloudData(a.id);
      await _nameDoc(a.username).delete();
      await _userDoc(a.id).delete();
      await user.delete();
    } catch (e) {
      return _msg(e);
    }
    final uid = a.id;
    current = null;
    await prefs.setBool('guest', false);
    _useOwner('guest'); // first leave the account, then forget its copies
    ledger.purgeOwner(uid);
    for (final k in ['settings', 'photo', 'settings_ts', 'photo_ts', 'profile']) {
      await prefs.remove('$k:$uid');
    }
    status = AuthStatus.signedOut;
    notifyListeners();
    return null;
  }

  Future<void> signOut() async {
    await cloud.flush(); // send edits still waiting, before the session ends
    await _fa.signOut();
    current = null;
    await prefs.setBool('guest', false);
    _useOwner('guest');
    status = AuthStatus.signedOut;
    notifyListeners();
  }

  Future<void> continueAsGuest() async {
    await prefs.setBool('guest', true);
    _useOwner('guest');
    status = AuthStatus.guest;
    notifyListeners();
  }

  Future<void> leaveGuest({bool toSignUp = false}) async {
    openSignUp = toSignUp;
    await prefs.setBool('guest', false);
    status = AuthStatus.signedOut;
    notifyListeners();
  }

  // ---- profile edits -------------------------------------------------------

  // true = free, false = taken, null = couldn't ask the server (no internet).
  Future<bool?> isUsernameAvailable(String name) async {
    final u = name.trim().toLowerCase();
    try {
      final d = await _nameDoc(u).get(const GetOptions(source: Source.server));
      return !d.exists || d.data()?['uid'] == current?.id;
    } catch (_) {
      return null;
    }
  }

  Future<String?> changeUsername(String name) async {
    final a = current;
    if (a == null) return _genericMsg;
    final u = name.trim().toLowerCase();
    if (u == a.username) return null;
    final bad = usernameError(u);
    if (bad != null) return bad;
    try {
      final ok = await _db.runTransaction<bool>((tx) async {
        if ((await tx.get(_nameDoc(u))).exists) return false;
        tx.set(_nameDoc(u), {'uid': a.id, 'email': a.email});
        tx.delete(_nameDoc(a.username));
        tx.update(_userDoc(a.id), {'username': u});
        return true;
      });
      if (!ok) return _takenMsg;
    } catch (e) {
      return _msg(e);
    }
    a.username = u;
    _writeCache(a);
    notifyListeners();
    return null;
  }

  Future<String?> changePassword(String oldPass, String newPass) async {
    final user = _fa.currentUser;
    final a = current;
    if (user == null || a == null) return _genericMsg;
    final weak = passwordProblem(newPass, username: username);
    if (weak != null) return weak;
    try {
      await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(email: a.email, password: oldPass));
      await user.updatePassword(newPass);
      return null;
    } on FirebaseAuthException catch (e) {
      return _isWrongLogin(e) ? 'الباسورد الحالي غلط' : _msg(e);
    } catch (e) {
      return _msg(e);
    }
  }

  // Keeps the account's name and phone in step with the profile screen.
  // Offline, Firestore keeps the change and sends it when the internet is back,
  // so this does not wait for the server.
  Future<void> updateProfile(
      {required String fullName, required String phone}) async {
    final a = current;
    if (a == null) return;
    final (f, l) = splitName(fullName);
    a.first = f;
    a.last = l;
    a.phone = phone;
    _writeCache(a);
    unawaited(_userDoc(a.id)
        .update({'first': f, 'last': l, 'phone': phone})
        .catchError((Object _) {}));
    notifyListeners();
  }
}
