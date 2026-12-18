// Bottom sheet to set destinations and take payment for the selected seats.
import 'package:flutter/material.dart';

import 'package:microbus/data/trip_state.dart';

// Payment / destination sheet for the currently selected seats.
class PaySheet extends StatefulWidget {
  final TripState s;
  const PaySheet(this.s, {super.key});
  @override
  State<PaySheet> createState() => _PaySheetState();
}

class _PaySheetState extends State<PaySheet> {
  late final List<int> seats;
  late final Map<int, String?> dests;
  final ctrl = TextEditingController();

  TripState get s => widget.s;

  @override
  void initState() {
    super.initState();
    seats = s.selected.toList()..sort();
    dests = {for (final n in seats) n: s.active(n)!.dest};
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  int get due => dests.entries
      .where((e) => e.value != null)
      .fold(0, (t, e) => t + s.fareBetween(s.active(e.key)!.from, e.value!));

  @override
  Widget build(BuildContext context) {
    final given = int.tryParse(ctrl.text) ?? 0;
    final allSet = dests.values.every((d) => d != null);
    final canPay = allSet && due > 0 && given >= due;
    final stations = s.stations;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final n in seats)
            Row(children: [
              Text('كرسي $n  ', style: const TextStyle(fontSize: 16)),
              Expanded(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: dests[n],
                  hint: const Text('الوجهة'),
                  items: [
                    for (final st in stations
                        .skip(stations.indexOf(s.active(n)!.from) + 1))
                      DropdownMenuItem(
                        value: st,
                        child: Text(
                            '$st  (${s.fareBetween(s.active(n)!.from, st)})'),
                      ),
                  ],
                  onChanged: (v) => setState(() => dests[n] = v),
                ),
              ),
            ]),
          if (seats.length > 1)
            Row(children: [
              const Text('الكل ← '),
              Expanded(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: null,
                  hint: const Text('نفس الوجهة لكل المختارين'),
                  items: [
                    for (final st in stations.skip(1))
                      DropdownMenuItem(value: st, child: Text(st)),
                  ],
                  onChanged: (v) => setState(() {
                    if (v == null) return;
                    for (final n in seats) {
                      final from = stations.indexOf(s.active(n)!.from);
                      if (stations.indexOf(v) > from) dests[n] = v;
                    }
                  }),
                ),
              ),
            ]),
          const SizedBox(height: 8),
          TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'المبلغ المستلم', border: OutlineInputBorder()),
            onChanged: (_) => setState(() {}),
          ),
          Wrap(spacing: 6, children: [
            for (final v in [5, 10, 20, 50, 100])
              ActionChip(
                  label: Text('$v'),
                  onPressed: () => setState(() => ctrl.text = '$v')),
            ActionChip(
                label: const Text('بالظبط'),
                onPressed: () => setState(() => ctrl.text = '$due')),
          ]),
          const SizedBox(height: 8),
          Text('المطلوب: $due',
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          if (given > 0 && given < due)
            Text('ناقص ${due - given}',
                style: const TextStyle(color: Colors.red, fontSize: 16)),
          if (given >= due && due > 0)
            Text('الباقي: ${given - due}',
                style: const TextStyle(color: Colors.green, fontSize: 16)),
          const SizedBox(height: 8),
          Row(children: [
            FilledButton.tonal(
              onPressed: allSet
                  ? () {
                      s.saveDests(
                          {for (final e in dests.entries) e.key: e.value!});
                      Navigator.pop(context);
                    }
                  : null,
              child: const Text('حفظ الوجهة بدون دفع'),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: canPay
                    ? () {
                        s.pay({for (final e in dests.entries) e.key: e.value!},
                            given);
                        Navigator.pop(context);
                      }
                    : null,
                child: const Text('تأكيد الدفع'),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
