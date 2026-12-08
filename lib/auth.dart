import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ledger.dart';
import 'models.dart';

enum Role { driver, customer }

enum AuthStatus { loading, signedOut, guest, driver, customer }

const _genericMsg = 'حصلت مشكلة، جرّب تاني';
const _wrongMsg = 'الإيميل (أو اسم المستخدم) أو الباسورد غلط';
const _takenMsg = 'اسم المستخدم ده مستخدم بالفعل';

// One account, kept on this phone for now. The password is never stored:
// only a salted, repeatedly-hashed copy of it.
class Account {
  final String id;
  final String email; // lower case
  String username; // lower case, unique
  final String role; // 'driver' | 'customer'
  String first;
  String last;
  String phone;
  String salt;
  String hash;
  final int createdAt;

  Account({
    required this.id,
    required this.email,
    required this.username,
    required this.role,
    required this.first,
    required this.last,
    required this.phone,
    required this.salt,
    required this.hash,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'username': username,
        'role': role,
        'first': first,
        'last': last,
        'phone': phone,
        'salt': salt,
        'hash': hash,
        'createdAt': createdAt,
      };

  factory Account.fromJson(Map<String, dynamic> j) => Account(
        id: j['id'] as String,
        email: j['email'] as String,
        username: j['username'] as String,
        role: (j['role'] as String?) ?? 'driver',
        first: (j['first'] as String?) ?? '',
        last: (j['last'] as String?) ?? '',
        phone: (j['phone'] as String?) ?? '',
        salt: j['salt'] as String,
        hash: j['hash'] as String,
        createdAt: (j['createdAt'] as num?)?.toInt() ?? 0,
      );
}

String _hash(String password, String salt) {
  List<int> d = utf8.encode('$salt:$password');
  for (var i = 0; i < 2000; i++) {
    d = sha256.convert(d).bytes;
  }
  return base64Encode(d);
}

String _newSalt() {
  final r = Random.secure();
  return base64Encode(List<int>.generate(16, (_) => r.nextInt(256)));
}

String _newId() =>
    'u${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
    '${Random().nextInt(1 << 20).toRadixString(36)}';

bool _same(String a, String b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return diff == 0;
}

class AuthController extends ChangeNotifier {
  final SharedPreferences prefs;
  final AppStore store;
  final Ledger ledger;
  AuthController(this.prefs, this.store, this.ledger);

  AuthStatus status = AuthStatus.loading;
  Account? current;
  List<Account> _accounts = [];

  bool get _guestFlag => prefs.getBool('guest') ?? false;

  // Whose data the app shows: the account id, or 'guest'.
  String get ownerId => current?.id ?? 'guest';
  String get username => current?.username ?? '';
  String get email => current?.email ?? '';

  String get displayName {
    final a = current;
    if (a == null) return store.driverName;
    final full = '${a.first} ${a.last}'.trim();
    return full.isEmpty ? a.username : full;
  }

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

  // Async on purpose: today it looks at the accounts on this phone; with
  // Firebase it will ask the server, and the screens won't need to change.
  Future<bool> isUsernameAvailable(String name) async {
    final u = name.trim().toLowerCase();
    return !_accounts.any((a) => a.username == u && a.id != current?.id);
  }

  Future<String?> changeUsername(String name) async {
    final a = current;
    if (a == null) return _genericMsg;
    final u = name.trim().toLowerCase();
    if (u == a.username) return null;
    final bad = usernameError(u);
    if (bad != null) return bad;
    if (!await isUsernameAvailable(u)) return _takenMsg;
    a.username = u;
    await _saveAccounts();
    notifyListeners();
    return null;
  }

  Future<String?> changePassword(String oldPass, String newPass) async {
    final a = current;
    if (a == null) return _genericMsg;
    if (!_same(a.hash, _hash(oldPass, a.salt))) return 'الباسورد الحالي غلط';
    if (newPass.length < 8) return '8 حروف على الأقل';
    a.salt = _newSalt();
    a.hash = _hash(newPass, a.salt);
    await _saveAccounts();
    return null;
  }

  // Keeps the account's name and phone in step with the profile screen.
  Future<void> updateProfile({required String fullName, required String phone}) async {
    final a = current;
    if (a == null) return;
    final (f, l) = splitName(fullName);
    a.first = f;
    a.last = l;
    a.phone = phone;
    await _saveAccounts();
    notifyListeners();
  }

  // The username every new account starts with: the part of the email before
  // the @ (abc@gmail.com -> abc). A number is added if it is already taken.
  static String defaultUsername(String email) {
    final local = email.trim().toLowerCase().split('@').first;
    final clean = local.replaceAll(RegExp(r'[^a-z0-9._-]'), '');
    return clean.isEmpty ? 'user' : clean;
  }

  Future<void> init() async {
    _accounts = _readAccounts();
    final sid = prefs.getString('session');
    Account? acc;
    for (final a in _accounts) {
      if (a.id == sid) acc = a;
    }
    if (acc != null) {
      _enter(acc);
      return;
    }
    _useOwner('guest');
    status = _guestFlag ? AuthStatus.guest : AuthStatus.signedOut;
    notifyListeners();
  }

  List<Account> _readAccounts() {
    final raw = prefs.getString('accounts');
    if (raw == null) return [];
    try {
      return [
        for (final e in jsonDecode(raw) as List)
          Account.fromJson(e as Map<String, dynamic>)
      ];
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveAccounts() => prefs.setString(
      'accounts', jsonEncode([for (final a in _accounts) a.toJson()]));

  void _useOwner(String o) {
    store.switchOwner(o);
    ledger.setOwner(o);
  }

  void _enter(Account a) {
    current = a;
    prefs.setString('session', a.id);
    _useOwner(a.id);
    status = a.role == 'customer' ? AuthStatus.customer : AuthStatus.driver;
    notifyListeners();
  }

  String _freeUsername(String base) {
    var name = base;
    var i = 2;
    while (_accounts.any((a) => a.username == name)) {
      name = '$base$i';
      i++;
    }
    return name;
  }

  // [identifier] is an email (has an @) or a username.
  Account? _find(String identifier) {
    final t = identifier.trim().toLowerCase();
    if (t.isEmpty) return null;
    for (final a in _accounts) {
      if (t.contains('@') ? a.email == t : a.username == t) return a;
    }
    return null;
  }

  Future<String?> signIn(String identifier, String password) async {
    try {
      final acc = _find(identifier);
      if (acc == null || !_same(acc.hash, _hash(password, acc.salt))) {
        return _wrongMsg;
      }
      // Whatever the guest recorded on this phone joins the account.
      ledger.moveOwner('guest', acc.id);
      _enter(acc);
      return null;
    } catch (_) {
      return _genericMsg;
    }
  }

  Future<String?> signUp({
    required Role role,
    required String first,
    required String last,
    required String email,
    required String password,
    String phone = '',
  }) async {
    try {
      final mail = email.trim().toLowerCase();
      if (_accounts.any((a) => a.email == mail)) {
        return 'الإيميل ده مسجّل قبل كده';
      }
      final salt = _newSalt();
      final acc = Account(
        id: _newId(),
        email: mail,
        username: _freeUsername(defaultUsername(mail)),
        role: role.name,
        first: first,
        last: last,
        phone: phone,
        salt: salt,
        hash: _hash(password, salt),
        createdAt: DateTime.now().millisecondsSinceEpoch,
      );
      _accounts.add(acc);
      await _saveAccounts();
      // The guest's records and settings move into the new account.
      ledger.moveOwner('guest', acc.id);
      store.moveGuestTo(acc.id);
      store.driverName = '$first $last'.trim();
      if (phone.isNotEmpty) store.phone = phone;
      store.changed();
      _enter(acc);
      return null;
    } catch (_) {
      return _genericMsg;
    }
  }

  Future<void> signOut() async {
    current = null;
    await prefs.remove('session');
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

  // Set when a guest taps "create account": the auth screen then opens on
  // sign-up with the guest's name and phone already filled in.
  bool openSignUp = false;

  Future<void> leaveGuest({bool toSignUp = false}) async {
    openSignUp = toSignUp;
    await prefs.setBool('guest', false);
    status = AuthStatus.signedOut;
    notifyListeners();
  }
}
