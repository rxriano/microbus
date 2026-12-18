// Editors for a line: its stations and fares.
import 'package:flutter/material.dart';

import 'package:microbus/data/app_store.dart';
import 'package:microbus/data/line.dart';
import 'package:microbus/data/trip_state.dart';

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
