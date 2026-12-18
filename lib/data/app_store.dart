// Per-account settings: lines, plate, phones, photo and dark mode.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:microbus/data/line.dart';

class AppStore extends ChangeNotifier {
  final SharedPreferences prefs;
  List<Line> lines = [];
  int selected = 0;
  bool dark = false;
  String driverName = '';
  String plateLetters = '';
  String plateDigits = '';
  String phone = '';
  String phone2 = '';
  String photoB64 = ''; // stored under its own key
  bool materialYou = false;

  // Settings are kept per account ('guest' when nobody is signed in).
  String owner = 'guest';
  String _k(String base) => '$base:$owner';

  // Cloud sync (see cloud_sync.dart). CloudSync sets these two hooks; they run
  // after a change the person made, never while loading or applying.
  void Function()? onSettingsChanged;
  void Function()? onPhotoChanged;
  bool _quiet = false;

  // When this account's settings / photo last changed on this phone (millis).
  // The newer side (phone or cloud) wins when they are compared.
  int get settingsTs => prefs.getInt(_k('settings_ts')) ?? 0;
  int get photoTs => prefs.getInt(_k('photo_ts')) ?? 0;

  int stampSettings() {
    final t = DateTime.now().millisecondsSinceEpoch;
    prefs.setInt(_k('settings_ts'), t);
    return t;
  }

  int stampPhoto() {
    final t = DateTime.now().millisecondsSinceEpoch;
    prefs.setInt(_k('photo_ts'), t);
    return t;
  }

  Map<String, dynamic> _settingsMap() => {
        'lines': [for (final l in lines) l.toJson()],
        'selected': selected,
        'dark': dark,
        'driverName': driverName,
        'plateLetters': plateLetters,
        'plateDigits': plateDigits,
        'phone': phone,
        'phone2': phone2,
        'materialYou': materialYou,
      };

  String settingsJson() => jsonEncode(_settingsMap());

  void _notifyQuietly() {
    _quiet = true;
    try {
      notifyListeners();
    } finally {
      _quiet = false;
    }
  }

  // The other phone's newer settings / photo, downloaded by CloudSync.
  void applyCloudSettings(String json, int ts) {
    prefs.setString(_k('settings'), json);
    prefs.setInt(_k('settings_ts'), ts);
    _load();
    _notifyQuietly();
  }

  void applyCloudPhoto(String b64, int ts) {
    photoB64 = b64;
    prefs.setString(_k('photo'), b64);
    prefs.setInt(_k('photo_ts'), ts);
    _notifyQuietly();
  }

  AppStore(this.prefs) {
    _load(firstTime: true);
  }

  void _load({bool firstTime = false}) {
    var raw = prefs.getString(_k('settings'));
    photoB64 = prefs.getString(_k('photo')) ?? '';
    if (owner == 'guest') {
      // data saved before accounts existed
      raw ??= prefs.getString('settings');
      if (photoB64.isEmpty) photoB64 = prefs.getString('photo') ?? '';
    }
    lines = [];
    selected = 0;
    driverName = '';
    plateLetters = '';
    plateDigits = '';
    phone = '';
    phone2 = '';
    materialYou = false;
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        lines = [
          for (final e in j['lines'] as List)
            Line.fromJson(e as Map<String, dynamic>)
        ];
        selected = (j['selected'] as int?) ?? 0;
        // dark mode is a device choice: only read at app start
        if (firstTime) dark = (j['dark'] as bool?) ?? false;
        driverName = (j['driverName'] as String?) ?? '';
        plateLetters = (j['plateLetters'] as String?) ?? '';
        plateDigits = (j['plateDigits'] as String?) ?? '';
        phone = (j['phone'] as String?) ?? '';
        phone2 = (j['phone2'] as String?) ?? '';
        materialYou = (j['materialYou'] as bool?) ?? false;
      } catch (_) {
        lines = [];
      }
    }
    if (lines.isEmpty) lines = [Line.demo()];
    selected = selected.clamp(0, lines.length - 1).toInt();
  }

  // Sign in / sign out: show another account's settings.
  void switchOwner(String o) {
    if (o == owner) return;
    owner = o;
    _load();
    _notifyQuietly(); // only showing another account, nothing changed
  }

  // Sign-up from guest mode: the new account inherits the guest's settings
  // (lines, fares, profile, photo) and the guest slot is cleared.
  void moveGuestTo(String newOwner) {
    if (owner != 'guest') return;
    owner = newOwner;
    prefs.setString(_k('photo'), photoB64);
    notifyListeners(); // saves the settings under the new account
    for (final k in ['settings:guest', 'photo:guest', 'settings', 'photo']) {
      prefs.remove(k);
    }
  }

  Line get line => lines[selected];

  void setPhoto(String b64) {
    photoB64 = b64;
    prefs.setString(_k('photo'), b64);
    if (owner != 'guest') {
      stampPhoto();
      onPhotoChanged?.call();
    }
    notifyListeners(); // also saves the other fields changed just before
  }

  void setMaterialYou(bool v) {
    materialYou = v;
    notifyListeners();
  }

  void setDark(bool v) {
    dark = v;
    _notifyQuietly(); // a choice per phone: not uploaded
  }

  // Call after mutating a line, the lines list, or `selected`.
  void changed() => notifyListeners();

  @override
  void notifyListeners() {
    super.notifyListeners();
    prefs.setString(_k('settings'), jsonEncode(_settingsMap()));
    if (!_quiet && owner != 'guest') {
      stampSettings();
      onSettingsChanged?.call();
    }
  }
}
