// Month calendar with income, expenses and net per day.
import 'package:flutter/material.dart';

import 'package:microbus/data/ledger.dart';
import 'package:microbus/data/trip_state.dart';
import 'package:microbus/features/finance/day_screen.dart';
import 'package:microbus/features/finance/finance_format.dart';

class _MonthSummary {
  final int income;
  final int spent;
  const _MonthSummary(this.income, this.spent);
  int get net => income - spent;
}

// ---------------------------------------------------------------------------
// Month / Year screen
// ---------------------------------------------------------------------------
class CalendarScreen extends StatefulWidget {
  final Ledger ledger;
  final TripState trip;
  const CalendarScreen(this.ledger, this.trip, {super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late int year;
  late int month;
  bool yearView = false;

  Ledger get l => widget.ledger;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    year = now.year;
    month = now.month;
  }

  void _shift(int delta) => setState(() {
    if (yearView) {
      year += delta;
    } else {
      month += delta;
      if (month > 12) {
        month = 1;
        year++;
      } else if (month < 1) {
        month = 12;
        year--;
      }
    }
  });

  void _openDay(DateTime date) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DayScreen(l, widget.trip, date)),
    );
  }

  Widget _nav(String label) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      IconButton(
        tooltip: yearView ? 'السنة اللي فاتت' : 'الشهر اللي فات',
        icon: const Icon(Icons.chevron_right),
        onPressed: () => _shift(-1),
      ),
      Text(
        label,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      IconButton(
        tooltip: yearView ? 'السنة الجاية' : 'الشهر الجاي',
        icon: const Icon(Icons.chevron_left),
        onPressed: () => _shift(1),
      ),
    ],
  );

  Widget _kv(String label, int v, Color c) => Expanded(
    child: Column(children: [
      Text(label, style: const TextStyle(fontSize: 12)),
      Text(
        formatMoney(v),
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: c),
      ),
    ]),
  );

  Widget _monthSummary(List<Entry> es, int worked, int rest) {
    final inc = sumIncome(es);
    final fuel = es
        .where((e) => e.kind == EntryKind.fuel)
        .fold(0, (t, e) => t + e.amount);
    final maint = es
        .where((e) => e.kind == EntryKind.maintenance)
        .fold(0, (t, e) => t + e.amount);
    final other = es
        .where((e) => e.kind == EntryKind.other)
        .fold(0, (t, e) => t + e.amount);
    final tripsCount = es.where((e) => e.kind == EntryKind.trip).length;
    final net = inc - sumExpense(es);

    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          const Text('صافي الشهر', style: TextStyle(fontSize: 13)),
          Text(
            formatSigned(net),
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.bold,
              color: netColor(net),
            ),
          ),
          const SizedBox(height: 8),
          Row(children: [
            _kv('الدخل', inc, Colors.green.shade600),
            _kv('وقود', fuel, Colors.red.shade600),
            _kv('صيانة', maint, Colors.red.shade600),
            _kv('أخرى', other, Colors.red.shade600),
          ]),
          const SizedBox(height: 8),
          Text(
            'رحلات: $tripsCount  ·  أيام شغل: $worked  ·  أيام راحة: $rest',
            style: const TextStyle(fontSize: 12),
          ),
        ]),
      ),
    );
  }

  Widget _cell(int day, Map<int, int> nets, bool today) {
    final has = nets.containsKey(day);
    final net = nets[day] ?? 0;
    final tripsCount = l
        .forDay(dayKey(DateTime(year, month, day)))
        .where((e) => e.kind == EntryKind.trip)
        .length;
    final cs = Theme.of(context).colorScheme;
    final bg = !has
        ? null
        : (net > 0
        ? Colors.green.withAlpha(50)
        : (net < 0 ? Colors.red.withAlpha(50) : Colors.grey.withAlpha(40)));
    final date = DateTime(year, month, day);

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _openDay(date),
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          border: today ? Border.all(color: cs.primary, width: 2) : null,
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('$day', style: const TextStyle(fontWeight: FontWeight.bold)),
          if (has)
            Text(
              formatSigned(net),
              style: TextStyle(fontSize: 10, color: netColor(net)),
            ),
          if (tripsCount > 0)
            Text('$tripsCount رحلة', style: const TextStyle(fontSize: 9)),
        ]),
      ),
    );
  }

  Widget _monthBody() {
    final es = l.forMonth(year, month);
    final nets = l.netByDay(year, month);
    final now = DateTime.now();
    final daysIn = DateTime(year, month + 1, 0).day;
    final passed = (year == now.year && month == now.month)
        ? now.day
        : (DateTime(year, month, 1).isBefore(DateTime(now.year, now.month, 1))
        ? daysIn
        : 0);
    final worked = nets.keys.length;
    final rest = (passed - worked).clamp(0, 31).toInt();
    final lead = weekdayColumn(DateTime(year, month, 1));
    final maintList = es
        .where((e) => e.kind == EntryKind.maintenance)
        .toList()
      ..sort((a, b) => a.day.compareTo(b.day));

    return ListView(padding: const EdgeInsets.all(12), children: [
      _nav('${kMonths[month - 1]} $year'),
      _monthSummary(es, worked, rest),
      const SizedBox(height: 8),
      Row(children: [
        for (final w in kWeekdays)
          Expanded(
            child: Center(
              child: Text(w, style: const TextStyle(fontSize: 11)),
            ),
          ),
      ]),
      const SizedBox(height: 4),
      GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        childAspectRatio: 0.78,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (var i = 0; i < lead; i++) const SizedBox(),
          for (var d = 1; d <= daysIn; d++)
            _cell(
              d,
              nets,
              year == now.year && month == now.month && d == now.day,
            ),
        ],
      ),
      if (maintList.isNotEmpty) ...[
        const SizedBox(height: 12),
        const Text(
          'صيانة الشهر',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        for (final e in maintList)
          ListTile(
            dense: true,
            leading: const Icon(Icons.build),
            title: Text(e.note.isEmpty ? e.kind.label : e.note),
            subtitle: Text(
              '${parseDayKey(e.day).day} ${kMonths[month - 1]}',
            ),
            trailing: Text(
              '-${formatMoney(e.amount)}',
              style: TextStyle(color: Colors.red.shade600),
            ),
            onTap: () => _openDay(parseDayKey(e.day)),
          ),
      ],
    ]);
  }

  Widget _yearBody() {
    final monthsData = [
      for (var m = 1; m <= 12; m++)
            () {
          final es = l.forMonth(year, m);
          return _MonthSummary(sumIncome(es), sumExpense(es));
        }(),
    ];
    final totalIncome = monthsData.fold(0, (t, x) => t + x.income);
    final totalSpent = monthsData.fold(0, (t, x) => t + x.spent);
    final totalNet = totalIncome - totalSpent;

    return ListView(padding: const EdgeInsets.all(12), children: [
      _nav('$year'),
      Card(
        elevation: 0,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            const Text('صافي السنة', style: TextStyle(fontSize: 13)),
            Text(
              formatSigned(totalNet),
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.bold,
                color: netColor(totalNet),
              ),
            ),
            const SizedBox(height: 8),
            Row(children: [
              _kv('الدخل', totalIncome, Colors.green.shade600),
              _kv('المصاريف', totalSpent, Colors.red.shade600),
            ]),
          ]),
        ),
      ),
      const SizedBox(height: 6),
      for (var i = 0; i < 12; i++)
        ListTile(
          title: Text(kMonths[i]),
          subtitle: Text(
            'دخل ${formatMoney(monthsData[i].income)}  ·  مصاريف ${formatMoney(monthsData[i].spent)}',
          ),
          trailing: Text(
            formatSigned(monthsData[i].net),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: netColor(monthsData[i].net),
            ),
          ),
          onTap: () => setState(() {
            month = i + 1;
            yearView = false;
          }),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: l,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: const Text('الحسابات')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('شهري')),
              ButtonSegment(value: true, label: Text('سنوي')),
            ],
            selected: {yearView},
            onSelectionChanged: (s) => setState(() => yearView = s.first),
          ),
        ),
        Expanded(child: yearView ? _yearBody() : _monthBody()),
      ]),
    ),
  );
}
