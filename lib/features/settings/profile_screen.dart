// Profile screen: photo, name, plate, phones, username and password.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'package:microbus/auth/auth_controller.dart';
import 'package:microbus/data/app_store.dart';
import 'package:microbus/features/settings/change_password_dialog.dart';
import 'package:microbus/features/settings/delete_account_dialog.dart';
import 'package:microbus/features/settings/email_tile.dart';
import 'package:microbus/utils/digits.dart';
import 'package:microbus/widgets/avatar_cropper.dart';
import 'package:microbus/widgets/avatar_view.dart';
import 'package:microbus/widgets/plate_view.dart';

enum _Choice { save, discard, cancel }

class ProfileScreen extends StatefulWidget {
  final AppStore store;
  final AuthController auth;
  const ProfileScreen(this.store, this.auth, {super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

// Nothing is written until "حفظ". Leaving with unsaved changes (back button,
// back swipe, sign out...) asks first: save, discard, or stay.
class _ProfileScreenState extends State<ProfileScreen> {
  AppStore get store => widget.store;
  AuthController get auth => widget.auth;
  bool get _signedIn => auth.current != null;

  final name = TextEditingController();
  final phone = TextEditingController();
  final phone2 = TextEditingController();
  final letters = TextEditingController();
  final digits = TextEditingController();
  final username = TextEditingController();
  final _picker = ImagePicker();

  String _photo = ''; // draft photo (base64), saved with the rest
  Map<String, String> _saved = {}; // values as last saved
  bool _saving = false;

  // username check
  Timer? _debounce;
  bool _checking = false;
  bool? _userOk;
  String? _userMsg;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    for (final c in [name, phone, phone2, letters, digits, username]) {
      c.dispose();
    }
    super.dispose();
  }

  // Puts the fields back to what is saved.
  void _reset() {
    _debounce?.cancel();
    name.text = store.driverName;
    phone.text = store.phone;
    phone2.text = store.phone2;
    letters.text = store.plateLetters;
    digits.text = store.plateDigits;
    username.text = auth.username;
    _photo = store.photoB64;
    _saved = _values();
    _checking = false;
    _userOk = null;
    _userMsg = null;
  }

  Map<String, String> _values() => {
        'name': name.text.trim(),
        'phone': toLatinDigits(phone.text.trim()),
        'phone2': toLatinDigits(phone2.text.trim()),
        'letters': letters.text.trim(),
        'digits': toLatinDigits(digits.text.trim()),
        'username': username.text.trim().toLowerCase(),
        'photo': _photo,
      };

  bool get _dirty => !mapEquals(_values(), _saved);

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  // ---- username -----------------------------------------------------------

  void _onUsernameChanged(String v) {
    _debounce?.cancel();
    final u = v.trim().toLowerCase();
    setState(() {
      _checking = false;
      _userOk = null;
      _userMsg = null;
    });
    if (u == _saved['username']) return;
    final bad = AuthController.usernameError(u);
    if (bad != null) {
      setState(() {
        _userOk = false;
        _userMsg = bad;
      });
      return;
    }
    setState(() => _checking = true);
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      final ok = await auth.isUsernameAvailable(u);
      // ignore the answer if the text changed meanwhile
      if (!mounted || username.text.trim().toLowerCase() != u) return;
      setState(() {
        _checking = false;
        _userOk = ok;
        _userMsg = switch (ok) {
          true => 'متاح',
          false => 'اسم المستخدم ده مستخدم بالفعل',
          null => 'مش قادر أتأكد دلوقتي، اتأكد من النت',
        };
      });
    });
  }

  // ---- save / discard -----------------------------------------------------

  Future<bool> _save() async {
    if (_phoneError(phone.text) != null || _phoneError(phone2.text) != null) {
      _snack('صحّح رقم التليفون الأول');
      return false;
    }
    setState(() => _saving = true);
    try {
      final v = _values();
      if (_signedIn && v['username'] != _saved['username']) {
        final err = await auth.changeUsername(v['username']!);
        if (err != null) {
          if (mounted) {
            setState(() {
              _userOk = false;
              _userMsg = err;
            });
            _snack(err);
          }
          return false;
        }
      }
      store.driverName = v['name']!;
      store.phone = v['phone']!;
      store.phone2 = v['phone2']!;
      store.plateLetters = v['letters']!;
      store.plateDigits = v['digits']!;
      if (v['photo'] != store.photoB64) {
        store.setPhoto(v['photo']!); // also saves the fields above
      } else {
        store.changed();
      }
      if (_signedIn) {
        await auth.updateProfile(fullName: v['name']!, phone: v['phone']!);
      }
      if (mounted) setState(_reset);
      return true;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<_Choice> _ask() async =>
      await showDialog<_Choice>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('حفظ التغييرات؟'),
          content: const Text('عدّلت في البروفايل. تحب تحفظ التعديلات ولا تتجاهلها؟'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, _Choice.cancel),
                child: const Text('إلغاء')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, _Choice.discard),
                child: const Text('تجاهل')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, _Choice.save),
                child: const Text('حفظ')),
          ],
        ),
      ) ??
      _Choice.cancel;

  // The save button in the app bar.
  Future<void> _onSavePressed() async {
    switch (await _ask()) {
      case _Choice.save:
        if (await _save() && mounted) _snack('اتحفظ ✓');
      case _Choice.discard:
        setState(_reset);
      case _Choice.cancel:
        break;
    }
  }

  // Before leaving the screen: true = go ahead.
  Future<bool> _confirmLeave() async {
    if (!_dirty) return true;
    switch (await _ask()) {
      case _Choice.save:
        return _save();
      case _Choice.discard:
        return true;
      case _Choice.cancel:
        return false;
    }
  }

  // Back button / back swipe while there are unsaved changes.
  Future<void> _onBack() async {
    if (await _confirmLeave() && mounted) Navigator.pop(context);
  }

  // ---- photo --------------------------------------------------------------

  Future<void> _pick(ImageSource src) async {
    try {
      final f = await _picker.pickImage(
          source: src, maxWidth: 1600, maxHeight: 1600, imageQuality: 90);
      if (f == null) return;
      final bytes = await f.readAsBytes();
      if (!mounted) return;
      final cropped = await cropAvatar(context, bytes);
      if (cropped == null || !mounted) return;
      setState(() => _photo = base64Encode(cropped));
    } catch (_) {
      if (!mounted) return;
      _snack('تعذّر اختيار الصورة');
    }
  }

  void _photoMenu() => showModalBottomSheet(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('من المعرض'),
              onTap: () {
                Navigator.pop(ctx);
                _pick(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('من الكاميرا'),
              onTap: () {
                Navigator.pop(ctx);
                _pick(ImageSource.camera);
              },
            ),
            if (_photo.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.delete),
                title: const Text('حذف الصورة'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _photo = '');
                },
              ),
          ]),
        ),
      );

  String? _phoneError(String v) {
    final t = toLatinDigits(v.trim());
    if (t.isEmpty) return null;
    return RegExp(r'^01\d{9}$').hasMatch(t)
        ? null
        : 'رقم غير صحيح (11 رقم يبدأ بـ 01)';
  }

  void _changePassword() => showDialog(
        context: context,
        builder: (_) => ChangePasswordDialog(auth),
      ).then((ok) {
        if (ok == true && mounted) _snack('اتغيّر الباسورد ✓');
      });

  Future<void> _deleteAccount() async {
    final done = await showDialog<bool>(
      context: context,
      builder: (_) => DeleteAccountDialog(auth),
    );
    if (done == true && mounted) {
      Navigator.popUntil(context, (r) => r.isFirst);
    }
  }

  // ---- UI -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final dirty = _dirty;
    return PopScope(
      canPop: !dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('بروفايل السواق'),
          // In RTL the actions sit on the left.
          actions: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : TextButton.icon(
                      icon: const Icon(Icons.check),
                      label: const Text('حفظ'),
                      onPressed: dirty ? _onSavePressed : null,
                    ),
            ),
          ],
        ),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Center(
            child: Stack(children: [
              GestureDetector(
                onTap: _photoMenu,
                child: AvatarView(photoB64: _photo, radius: 52),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    icon: Icon(Icons.photo_camera,
                        size: 18,
                        color: Theme.of(context).colorScheme.onPrimary),
                    onPressed: _photoMenu,
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: name,
            decoration: const InputDecoration(
                labelText: 'اسم السواق (الأول أو ثنائي)',
                border: OutlineInputBorder()),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: phone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
                labelText: 'رقم التليفون (الأساسي)',
                errorText: _phoneError(phone.text),
                border: const OutlineInputBorder()),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: phone2,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
                labelText: 'رقم احتياطي (اختياري)',
                errorText: _phoneError(phone2.text),
                border: const OutlineInputBorder()),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 24),
          Center(
              child: PlateView(
                  letters: letters.text, digits: digits.text, scale: 1.2)),
          const SizedBox(height: 16),
          TextField(
            controller: letters,
            maxLength: 3,
            decoration: const InputDecoration(
                labelText: 'حروف اللوحة (عربي)', border: OutlineInputBorder()),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: digits,
            maxLength: 4,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'أرقام اللوحة', border: OutlineInputBorder()),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 8),
          ..._accountTiles(),
        ]),
      ),
    );
  }

  Widget? _usernameSuffix() {
    if (_checking) {
      return const Padding(
        padding: EdgeInsets.all(14),
        child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (_userOk == true) return const Icon(Icons.check_circle, color: Colors.green);
    if (_userOk == false) return const Icon(Icons.error_outline);
    return null;
  }

  List<Widget> _accountTiles() {
    final a = auth;
    if (a.status == AuthStatus.guest) {
      return [
        const Text('أنت داخل كضيف. بياناتك على الموبايل ده بس.'),
        const SizedBox(height: 8),
        FilledButton.icon(
          icon: const Icon(Icons.person_add),
          label: const Text('إنشاء حساب وحفظ بياناتي'),
          onPressed: () async {
            if (!await _confirmLeave() || !mounted) return;
            Navigator.popUntil(context, (r) => r.isFirst);
            a.leaveGuest(toSignUp: true);
          },
        ),
        TextButton(
          child: const Text('عندي حساب – تسجيل الدخول'),
          onPressed: () async {
            if (!await _confirmLeave() || !mounted) return;
            Navigator.popUntil(context, (r) => r.isFirst);
            a.leaveGuest();
          },
        ),
      ];
    }
    return [
      TextField(
        controller: username,
        textDirection: TextDirection.ltr,
        autocorrect: false,
        enableSuggestions: false,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9._-]')),
          TextInputFormatter.withFunction(
              (_, n) => n.copyWith(text: n.text.toLowerCase())),
        ],
        decoration: InputDecoration(
          labelText: 'اسم المستخدم',
          prefixText: '@',
          border: const OutlineInputBorder(),
          suffixIcon: _usernameSuffix(),
          helperText: _userOk == false ? null : _userMsg,
          helperStyle:
              TextStyle(color: _userOk == true ? Colors.green : null),
          errorText: _userOk == false ? _userMsg : null,
        ),
        onChanged: _onUsernameChanged,
      ),
      const SizedBox(height: 4),
      EmailTile(a),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.lock_outline),
        title: const Text('تغيير الباسورد'),
        trailing: const Icon(Icons.chevron_left),
        onTap: _changePassword,
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        icon: const Icon(Icons.logout),
        label: const Text('تسجيل الخروج'),
        onPressed: () async {
          if (!await _confirmLeave() || !mounted) return;
          Navigator.popUntil(context, (r) => r.isFirst);
          a.signOut();
        },
      ),
      const SizedBox(height: 24),
      TextButton.icon(
        style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error),
        icon: const Icon(Icons.delete_forever),
        label: const Text('حذف الحساب وكل بياناتي'),
        onPressed: _deleteAccount,
      ),
    ];
  }
}
