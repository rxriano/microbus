// Settings: lines list, dark mode, profile and about.
import 'package:flutter/material.dart';

import 'package:microbus/auth/auth_controller.dart';
import 'package:microbus/data/app_store.dart';
import 'package:microbus/data/line.dart';
import 'package:microbus/data/trip_state.dart';
import 'package:microbus/features/settings/about_screen.dart';
import 'package:microbus/features/settings/line_editor.dart';
import 'package:microbus/features/settings/profile_screen.dart';
import 'package:microbus/widgets/avatar_view.dart';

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
