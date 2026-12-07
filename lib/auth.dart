import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';

enum Role { driver, customer }

enum AuthStatus { loading, signedOut, guest, driver, customer }

const _notReadyMsg = 'الحسابات لسه ما اتفعّلتش على التطبيق ده';
const _genericMsg = 'حصلت مشكلة، جرّب تاني';

class AuthController extends ChangeNotifier {
  final SharedPreferences prefs;
  final AppStore store;
  AuthController(this.prefs, this.store);

  bool firebaseReady = false;
  AuthStatus status = AuthStatus.loading;
  String? _pendingRole; // role chosen during sign-up, before Firestore has it
  StreamSubscription<User?>? _sub;

  bool get _guestFlag => prefs.getBool('guest') ?? false;

  String get displayName => firebaseReady
      ? (FirebaseAuth.instance.currentUser?.displayName ?? store.driverName)
      : store.driverName;

  // If Firebase isn't configured yet, the app still works as guest-only.
  Future<void> init() async {
    try {
      await Firebase.initializeApp();
      firebaseReady = true;
    } catch (_) {
      firebaseReady = false;
    }
    if (firebaseReady) {
      _sub = FirebaseAuth.instance.authStateChanges().listen(_onUser);
    } else {
      status = _guestFlag ? AuthStatus.guest : AuthStatus.signedOut;
      notifyListeners();
    }
  }

  Future<void> _onUser(User? u) async {
    if (u == null) {
      status = _guestFlag ? AuthStatus.guest : AuthStatus.signedOut;
      notifyListeners();
      return;
    }
    String? role = _pendingRole ?? prefs.getString('role_${u.uid}');
    if (_pendingRole == null) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(u.uid)
            .get()
            .timeout(const Duration(seconds: 6));
        final r = doc.data()?['role'] as String?;
        if (r != null) {
          role = r;
          await prefs.setString('role_${u.uid}', r);
        }
      } catch (_) {
        // offline or rules not set: fall back to the cached role
      }
    }
    status = role == 'customer' ? AuthStatus.customer : AuthStatus.driver;
    notifyListeners();
  }

  Future<String?> signIn(String email, String password) async {
    if (!firebaseReady) return _notReadyMsg;
    try {
      await FirebaseAuth.instance
          .signInWithEmailAndPassword(email: email.trim(), password: password);
      return null;
    } on FirebaseAuthException catch (e) {
      return _msg(e.code);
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
    if (!firebaseReady) return _notReadyMsg;
    _pendingRole = role.name;
    try {
      final cred = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: email.trim(), password: password);
      final user = cred.user!;
      final full = '$first $last'.trim();
      await user.updateDisplayName(full);
      await prefs.setString('role_${user.uid}', role.name);
      store.driverName = full;
      store.phone = phone;
      store.changed();
      try {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'role': role.name,
          'firstName': first,
          'lastName': last,
          'email': email.trim(),
          'phone': phone,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } catch (_) {
        // the role is cached locally; Firestore can catch up later
      }
      _pendingRole = null;
      await _onUser(user);
      return null;
    } on FirebaseAuthException catch (e) {
      _pendingRole = null;
      return _msg(e.code);
    } catch (_) {
      _pendingRole = null;
      return _genericMsg;
    }
  }

  Future<String?> resetPassword(String email) async {
    if (!firebaseReady) return _notReadyMsg;
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
      return null;
    } on FirebaseAuthException catch (e) {
      return _msg(e.code);
    } catch (_) {
      return _genericMsg;
    }
  }

  Future<void> signOut() async {
    if (firebaseReady) await FirebaseAuth.instance.signOut();
    await prefs.setBool('guest', false);
    status = AuthStatus.signedOut;
    notifyListeners();
  }

  Future<void> continueAsGuest() async {
    await prefs.setBool('guest', true);
    status = AuthStatus.guest;
    notifyListeners();
  }

  Future<void> leaveGuest() async {
    await prefs.setBool('guest', false);
    status = AuthStatus.signedOut;
    notifyListeners();
  }

  String _msg(String code) {
    switch (code) {
      case 'invalid-email':
        return 'الإيميل مش صحيح';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'الإيميل أو الباسورد غلط';
      case 'email-already-in-use':
        return 'الإيميل ده مسجّل قبل كده';
      case 'weak-password':
        return 'الباسورد ضعيف';
      case 'network-request-failed':
        return 'مفيش نت. اتأكد من الاتصال وجرّب تاني';
      case 'too-many-requests':
        return 'محاولات كتير. استنى شوية وجرّب تاني';
      default:
        return 'حصلت مشكلة ($code)';
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
