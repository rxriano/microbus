import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'about.dart';
import 'auth.dart';
import 'avatar_cropper.dart';
import 'models.dart';
import 'profile.dart';
import 'validators.dart';

class SettingsScreen extends StatelessWidget {
  final AppStore store;
  final TripState trip;
  final AuthController auth;
  const SettingsScreen(this.store, this.trip, this.auth, {super.key});

  void _blocked(BuildContext context) =>
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('فيه رحلة شغالة. أنهِها الأول (رحلة جديدة) عشان تغيّر الخط')));

  void _select(BuildContext context, int i) {
    if (i == store.selected) return;
    if (trip.rides.isNotEmpty) {
      _blocked(context);
      return;
    }
    store.selected = i;
    store.changed();
    trip.setLine(store.line);
  }

  Future<void> _delete(BuildContext context, int i) async {
    if (store.lines.length <= 1) return;
    if (i == store.selected && trip.rides.isNotEmpty) {
      _blocked(context);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('حذف خط "${store.lines[i].name}"؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حذف')),
        ],
      ),
    );
    if (ok != true) return;
    final wasActive = i == store.selected;
    store.lines.removeAt(i);
    store.selected = wasActive
        ? 0
        : (store.selected > i ? store.selected - 1 : store.selected);
    store.changed();
    if (wasActive) trip.setLine(store.line);
  }

  void _add(BuildContext context) {
    final l = Line(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: 'خط جديد',
      stations: ['المحطة 1'],
    );
    store.lines.add(l);
    store.changed();
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => LineEditor(store, l, trip)));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => Scaffold(
          appBar: AppBar(title: const Text('الإعدادات')),
          body: ListView(children: [
            SwitchListTile(
              title: const Text('الوضع الداكن'),
              value: store.dark,
              onChanged: store.setDark,
            ),

            ListTile(
              leading: AvatarView(photoB64: store.photoB64, radius: 20),
              title: const Text('بروفايل السواق'),
              subtitle: Text(store.driverName.isEmpty
                  ? 'اسم السواق ورقم اللوحة'
                  : store.driverName),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => ProfileScreen(store, auth))),
            ),
            const Divider(),
            const ListTile(title: Text('الخطوط (اضغط لاختيار الخط الحالي)')),
            for (var i = 0; i < store.lines.length; i++)
              ListTile(
                leading: Icon(i == store.selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked),
                title: Text(store.lines[i].name),
                subtitle: Text('${store.lines[i].stations.length} محطات'),
                onTap: () => _select(context, i),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    icon: const Icon(Icons.edit),
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) =>
                                LineEditor(store, store.lines[i], trip))),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete),
                    onPressed: () => _delete(context, i),
                  ),
                ]),
              ),
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('إضافة خط'),
              onTap: () => _add(context),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('عن التطبيق'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const AboutScreen())),
            ),
          ]),
        ),
      );
}

class LineEditor extends StatefulWidget {
  final AppStore store;
  final Line line;
  final TripState trip;
  const LineEditor(this.store, this.line, this.trip, {super.key});
  @override
  State<LineEditor> createState() => _LineEditorState();
}

class _LineEditorState extends State<LineEditor> {
  late final TextEditingController name;
  Line get line => widget.line;
  AppStore get store => widget.store;
  // While a trip is running on this line, its stations are locked (prices stay editable).
  bool get locked =>
      widget.trip.rides.isNotEmpty && line.id == widget.trip.lineId;

  @override
  void initState() {
    super.initState();
    name = TextEditingController(text: line.name);
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  void _changed() {
    store.changed();
    setState(() {});
  }

  Future<void> _addStation() async {
    if (locked) return;
    final c = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('اسم المحطة'),
        content: TextField(controller: c, autofocus: true),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text.trim()),
              child: const Text('إضافة')),
        ],
      ),
    );
    if (v == null || v.isEmpty || v.contains('|') || line.stations.contains(v)) {
      return;
    }
    line.stations.add(v);
    _changed();
  }

  Future<void> _renameStation(String old) async {
    if (locked) return;
    final c = TextEditingController(text: old);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل اسم المحطة'),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text.trim()),
              child: const Text('حفظ')),
        ],
      ),
    );
    if (v == null || v.isEmpty || v == old || v.contains('|')) return;
    if (line.stations.contains(v)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('الاسم ده موجود بالفعل')));
      return;
    }
    line.stations[line.stations.indexOf(old)] = v;
    // Fares are keyed by station names, so move the old keys to the new name.
    final moved = <String, int>{};
    line.fares.removeWhere((k, f) {
      final parts = k.split('|');
      if (!parts.contains(old)) return false;
      final other = parts[0] == old ? parts[1] : parts[0];
      moved[fareKey(v, other)] = f;
      return true;
    });
    line.fares.addAll(moved);
    _changed();
  }

  void _removeStation(String st) {
    if (locked) return;
    line.stations.remove(st);
    line.fares.removeWhere((k, _) => k.split('|').contains(st));
    _changed();
  }

  @override
  Widget build(BuildContext context) {
    final n = line.stations.length;
    return Scaffold(
      appBar: AppBar(title: const Text('تعديل الخط')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        TextField(
          controller: name,
          decoration: const InputDecoration(
              labelText: 'اسم الخط', border: OutlineInputBorder()),
          onChanged: (v) {
            line.name = v;
            store.changed();
          },
        ),
        const SizedBox(height: 12),
        if (locked)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                  'فيه رحلة شغالة على الخط ده: أسماء المحطات وترتيبها مقفولين لحد ما تنهي الرحلة. الأسعار تقدر تعدّلها، والتعديل بيسري على الركاب الجداد بس.'),
            ),
          ),
        const Text('المحطات بالترتيب (اسحب لإعادة الترتيب)'),
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: !locked,
          onReorder: (o, nw) {
            if (locked) return;
            if (nw > o) nw--;
            line.stations.insert(nw, line.stations.removeAt(o));
            _changed();
          },
          children: [
            for (final st in line.stations)
              ListTile(
                key: ValueKey(st),
                title: Text(st),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                      tooltip: 'تعديل الاسم',
                      icon: const Icon(Icons.edit),
                      onPressed: locked ? null : () => _renameStation(st)),
                  IconButton(
                      tooltip: 'حذف',
                      icon: const Icon(Icons.delete),
                      onPressed: locked ? null : () => _removeStation(st)),
                ]),
              ),
          ],
        ),
        OutlinedButton.icon(
            onPressed: locked ? null : _addStation,
            icon: const Icon(Icons.add),
            label: const Text('إضافة محطة')),
        const SizedBox(height: 16),
        FilledButton.icon(
          icon: const Icon(Icons.table_chart),
          label: Text('جدول الأجرة (${n * (n - 1) ~/ 2} سعر)'),
          onPressed: n < 2
              ? null
              : () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => FareTablePage(store, line))).then(
              (_) => setState(() {})),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('السعر بين أي محطتين، نفسه في الاتجاهين.',
              style: TextStyle(fontSize: 12)),
        ),
      ]),
    );
  }
}

class FareTablePage extends StatefulWidget {
  final AppStore store;
  final Line line;
  const FareTablePage(this.store, this.line, {super.key});
  @override
  State<FareTablePage> createState() => _FareTablePageState();
}

class _FareTablePageState extends State<FareTablePage> {
  final pairs = <List<String>>[];
  final ctrls = <String, TextEditingController>{};

  @override
  void initState() {
    super.initState();
    final st = widget.line.stations;
    for (var i = 0; i < st.length; i++) {
      for (var j = i + 1; j < st.length; j++) {
        pairs.add([st[i], st[j]]);
        final f = widget.line.fare(st[i], st[j]);
        ctrls[fareKey(st[i], st[j])] =
            TextEditingController(text: f == 0 ? '' : '$f');
      }
    }
  }

  @override
  void dispose() {
    for (final c in ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('أجرة: ${widget.line.name}')),
        body: ListView(children: [
          for (final p in pairs)
            ListTile(
              title: Text('${p[0]} ← ${p[1]}'),
              trailing: SizedBox(
                width: 90,
                child: TextField(
                  controller: ctrls[fareKey(p[0], p[1])],
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  decoration: const InputDecoration(hintText: '0'),
                  onChanged: (v) {
                    widget.line.fares[fareKey(p[0], p[1])] =
                        int.tryParse(v) ?? 0;
                    widget.store.changed();
                  },
                ),
              ),
            ),
        ]),
      );
}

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
        builder: (_) => _PasswordDialog(auth),
      ).then((ok) {
        if (ok == true && mounted) _snack('اتغيّر الباسورد ✓');
      });

  Future<void> _deleteAccount() async {
    final done = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteDialog(auth),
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
      _EmailTile(a),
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

// The email, and whether it was confirmed (the link Firebase mails after sign-up).
class _EmailTile extends StatefulWidget {
  final AuthController auth;
  const _EmailTile(this.auth);
  @override
  State<_EmailTile> createState() => _EmailTileState();
}

class _EmailTileState extends State<_EmailTile> {
  bool _busy = false;
  String? _msg;

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _msg = null;
    });
    final err = await widget.auth.sendVerification();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _msg = err ?? 'بعتنالك رسالة التأكيد (بص في الـ Spam كمان)';
    });
  }

  Future<void> _check() async {
    setState(() {
      _busy = true;
      _msg = null;
    });
    final ok = await widget.auth.refreshVerified();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _msg = ok ? null : 'لسه ما اتأكدش. افتح الرابط اللي في الرسالة وجرّب تاني';
    });
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.auth;
    final ok = a.emailVerified;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading:
            Icon(ok ? Icons.mark_email_read_outlined : Icons.email_outlined),
        title: Text(a.email, textDirection: TextDirection.ltr),
        subtitle: Text(ok ? 'الإيميل متأكد ✓' : 'الإيميل لسه ما اتأكدش'),
      ),
      if (!ok)
        Wrap(spacing: 8, children: [
          TextButton(
              onPressed: _busy ? null : _send,
              child: const Text('ابعت رسالة التأكيد')),
          TextButton(
              onPressed: _busy ? null : _check,
              child: const Text('أنا أكدته')),
        ]),
      if (_msg != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(_msg!, style: const TextStyle(fontSize: 12)),
        ),
    ]);
  }
}

// Asks for the password, then deletes the account and all its data.
class _DeleteDialog extends StatefulWidget {
  final AuthController auth;
  const _DeleteDialog(this.auth);
  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  final pass = TextEditingController();
  bool hide = true;
  bool busy = false;
  String? error;
  double slide = 0; // 1 = dragged all the way: armed

  bool get armed => slide >= 1;

  @override
  void dispose() {
    pass.dispose();
    super.dispose();
  }

  void _onSlide(double v) {
    final wasArmed = armed;
    setState(() => slide = v >= 0.97 ? 1.0 : v);
    if (!wasArmed && armed) HapticFeedback.mediumImpact();
  }

  // Let go before the end and it goes back: the slider must be taken all the way.
  void _onSlideEnd(double _) {
    if (!armed) setState(() => slide = 0);
  }

  Future<void> _go() async {
    if (pass.text.isEmpty) {
      setState(() => error = 'اكتب الباسورد');
      return;
    }
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('متأكد 100%؟'),
        content: const Text(
            'بعد الحذف مفيش أي طريقة ترجّع الحساب أو بياناتك.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('لأ، إلغاء')),
          FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(ctx).colorScheme.error,
                  foregroundColor: Theme.of(ctx).colorScheme.onError),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('أيوه، احذف')),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    final err = await widget.auth.deleteAccount(pass.text);
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      busy = false;
      error = err;
      slide = 0; // take it all the way again
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = armed ? Colors.red : cs.primary;
    return AlertDialog(
      title: const Text('حذف الحساب نهائيًا؟'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text(
              'هيتمسح من السحابة ومن الموبايل ده: حسابك واسم المستخدم والصورة والإعدادات وكل رحلاتك ومصروفاتك. مفيش رجوع.'),
          const SizedBox(height: 12),
          TextField(
            controller: pass,
            obscureText: hide,
            enabled: !busy,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: 'الباسورد (للتأكيد)',
              border: const OutlineInputBorder(),
              errorText: error,
              suffixIcon: IconButton(
                icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => hide = !hide),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(armed ? 'تمام ✓ اضغط متابعة' : 'اسحب الشريط لآخره للتأكيد',
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: armed ? c : null)),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: c,
              thumbColor: c,
              inactiveTrackColor: c.withAlpha(60),
              overlayColor: c.withAlpha(30),
            ),
            child: Slider(
              value: slide,
              onChanged: busy ? null : _onSlide,
              onChangeEnd: busy ? null : _onSlideEnd,
            ),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: busy ? null : () => Navigator.pop(context, false),
            child: const Text('إلغاء')),
        FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: cs.error, foregroundColor: cs.onError),
            onPressed: (busy || !armed) ? null : _go,
            child: busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('متابعة')),
      ],
    );
  }
}

// Asks for the current password, then the new one twice.
class _PasswordDialog extends StatefulWidget {
  final AuthController auth;
  const _PasswordDialog(this.auth);
  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _form = GlobalKey<FormState>();
  final old = TextEditingController();
  final pass = TextEditingController();
  final pass2 = TextEditingController();
  bool hide = true;
  bool busy = false;
  String? error;

  @override
  void dispose() {
    for (final c in [old, pass, pass2]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    final err = await widget.auth.changePassword(old.text, pass.text);
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      busy = false;
      error = err;
    });
  }

  Widget _field(TextEditingController c, String label,
          String? Function(String?) validator,
          {void Function(String)? onChanged}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: c,
          obscureText: hide,
          textDirection: TextDirection.ltr,
          onChanged: onChanged,
          validator: validator,
          decoration: InputDecoration(
              labelText: label, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('تغيير الباسورد'),
        content: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _field(old, 'الباسورد الحالي',
                  (v) => (v ?? '').isEmpty ? 'مطلوب' : null),
              _field(
                  pass,
                  'الباسورد الجديد',
                  (v) => passwordProblem(v ?? '',
                      username: widget.auth.username),
                  onChanged: (_) => setState(() {})),
              PasswordChecklist(pass.text),
              const SizedBox(height: 12),
              _field(pass2, 'تأكيد الباسورد الجديد',
                  (v) => v != pass.text ? 'مش متطابق' : null),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
                  label: Text(hide ? 'إظهار' : 'إخفاء'),
                  onPressed: () => setState(() => hide = !hide),
                ),
              ),
              if (error != null)
                Text(error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: busy ? null : () => Navigator.pop(context, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: busy ? null : _submit,
              child: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('تغيير')),
        ],
      );
}
