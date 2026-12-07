import 'package:flutter/material.dart';
import 'ledger.dart';
import 'models.dart';
import 'profile.dart';

const _months = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

// Week starts on Saturday (as in Egypt).
const _weekdays = ['سبت', 'أحد', 'اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة'];

String _money(int n) => n
    .toString()
    .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');

String _signed(int n) => n > 0 ? '+${_money(n)}' : _money(n);

int _weekdayCol(DateTime d) => (d.weekday + 1) % 7; // Saturday = 0

Color _netColor(int n) => n > 0
    ? Colors.green.shade600
    : (n < 0 ? Colors.red.shade600 : Colors.grey);

IconData _iconOf(EntryKind k) {
  switch (k) {
    case EntryKind.trip:
      return Icons.airport_shuttle;
    case EntryKind.income:
      return Icons.add_card;
    case EntryKind.fuel:
      return Icons.local_gas_station;
    case EntryKind.maintenance:
      return Icons.build;
    case EntryKind.other:
      return Icons.receipt_long;
  }
}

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
        _money(v),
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
            _signed(net),
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.bold,
              color: _netColor(net),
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
              _signed(net),
              style: TextStyle(fontSize: 10, color: _netColor(net)),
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
    final lead = _weekdayCol(DateTime(year, month, 1));
    final maintList = es
        .where((e) => e.kind == EntryKind.maintenance)
        .toList()
      ..sort((a, b) => a.day.compareTo(b.day));

    return ListView(padding: const EdgeInsets.all(12), children: [
      _nav('${_months[month - 1]} $year'),
      _monthSummary(es, worked, rest),
      const SizedBox(height: 8),
      Row(children: [
        for (final w in _weekdays)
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
              '${parseDayKey(e.day).day} ${_months[month - 1]}',
            ),
            trailing: Text(
              '-${_money(e.amount)}',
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
              _signed(totalNet),
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.bold,
                color: _netColor(totalNet),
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
          title: Text(_months[i]),
          subtitle: Text(
            'دخل ${_money(monthsData[i].income)}  ·  مصاريف ${_money(monthsData[i].spent)}',
          ),
          trailing: Text(
            _signed(monthsData[i].net),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: _netColor(monthsData[i].net),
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

// ---------------------------------------------------------------------------
// Day view
// ---------------------------------------------------------------------------
class DayScreen extends StatelessWidget {
  final Ledger ledger;
  final TripState trip;
  final DateTime date;
  const DayScreen(this.ledger, this.trip, this.date, {super.key});

  String get _key => dayKey(date);
  bool get _isToday => _key == dayKey(DateTime.now());

  Future<void> _manualIncome(BuildContext context, [Entry? existing]) async {
    final amountCtrl = TextEditingController(
      text: existing == null ? '' : '${existing.amount}',
    );
    final noteCtrl = TextEditingController(text: existing?.note ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'دخل يدوي' : 'تعديل الدخل'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: amountCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'المبلغ'),
          ),
          TextField(
            controller: noteCtrl,
            decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)'),
          ),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final v = int.tryParse(toLatinDigits(amountCtrl.text.trim())) ?? 0;
    if (v <= 0) return;
    final note = noteCtrl.text.trim().isEmpty ? 'دخل يدوي' : noteCtrl.text.trim();
    if (existing == null) {
      ledger.add(_key, EntryKind.income, v, note);
    } else {
      ledger.update(existing, kind: existing.kind, amount: v, note: note);
    }
  }

  Future<void> _openExpenseSheet(BuildContext context, [Entry? existing]) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ExpenseSheet(ledger, _key, existing),
    );
  }

  void _entryActions(BuildContext context, Entry e) => showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (e.kind != EntryKind.trip)
          ListTile(
            leading: const Icon(Icons.edit),
            title: const Text('تعديل'),
            onTap: () {
              Navigator.pop(ctx);
              if (e.kind == EntryKind.income) {
                _manualIncome(context, e);
              } else {
                _openExpenseSheet(context, e);
              }
            },
          ),
        ListTile(
          leading: const Icon(Icons.delete),
          title: const Text('حذف'),
          onTap: () {
            Navigator.pop(ctx);
            ledger.remove(e);
          },
        ),
      ]),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: ledger,
    builder: (context, _) {
      final es = ledger.forDay(_key);
      final inc = sumIncome(es);
      final exp = sumExpense(es);
      final net = inc - exp;
      final incomeEntries = es.where((e) => e.kind.isIncome).toList();
      final expenseEntries = es.where((e) => !e.kind.isIncome).toList();

      return Scaffold(
        appBar: AppBar(
          title: Text(
            '${_weekdays[_weekdayCol(date)]} ${date.day} ${_months[date.month - 1]}',
          ),
        ),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          Card(
            elevation: 0,
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(children: [
                const Text('صافي اليوم', style: TextStyle(fontSize: 13)),
                Text(
                  _signed(net),
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    color: _netColor(net),
                  ),
                ),
                const SizedBox(height: 4),
                Text('دخل ${_money(inc)}  ·  مصاريف ${_money(exp)}'),
              ]),
            ),
          ),
          if (_isToday && trip.paidFares > 0) ...[
            const SizedBox(height: 8),
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  'الرحلة الحالية لسه شغالة: متحصّل ${_money(trip.paidFares)}. بتتسجل هنا لما تدوس "رحلة جديدة".',
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: FilledButton.tonalIcon(
                icon: const Icon(Icons.add),
                label: const Text('دخل يدوي'),
                onPressed: () => _manualIncome(context),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.tonalIcon(
                icon: const Icon(Icons.add),
                label: const Text('مصروف'),
                onPressed: () => _openExpenseSheet(context),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          const Text(
            'الدخل',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          if (incomeEntries.isEmpty)
            const ListTile(dense: true, title: Text('مفيش رحلات اليوم ده')),
          for (final e in incomeEntries)
            ListTile(
              leading: Icon(_iconOf(e.kind)),
              title: Text(e.note.isEmpty ? e.kind.label : e.note),
              subtitle: e.kind == EntryKind.trip
                  ? const Text('رحلة')
                  : Text(e.kind.label),
              trailing: Text(
                '+${_money(e.amount)}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.green.shade600,
                ),
              ),
              onTap: () => _entryActions(context, e),
            ),
          const SizedBox(height: 8),
          const Text(
            'المصاريف',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          if (expenseEntries.isEmpty)
            const ListTile(dense: true, title: Text('مفيش مصاريف اليوم ده')),
          for (final e in expenseEntries)
            ListTile(
              leading: Icon(_iconOf(e.kind)),
              title: Text(e.note.isEmpty ? e.kind.label : e.note),
              subtitle: Text(e.kind.label),
              trailing: Text(
                '-${_money(e.amount)}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.red.shade600,
                ),
              ),
              onTap: () => _entryActions(context, e),
            ),
        ]),
      );
    },
  );
}

// ---------------------------------------------------------------------------
// Add / edit expense sheet
// ---------------------------------------------------------------------------
class _ExpenseSheet extends StatefulWidget {
  final Ledger ledger;
  final String day;
  final Entry? existing;
  const _ExpenseSheet(this.ledger, this.day, this.existing);

  @override
  State<_ExpenseSheet> createState() => _ExpenseSheetState();
}

class _ExpenseSheetState extends State<_ExpenseSheet> {
  static const _expenseKinds = [
    EntryKind.fuel,
    EntryKind.maintenance,
    EntryKind.other,
  ];

  static const _quick = <EntryKind, List<String>>{
    EntryKind.fuel: ['بنزين 80', 'بنزين 92', 'بنزين 95', 'سولار', 'غاز'],
    EntryKind.maintenance: [
      'تغيير زيت',
      'فلتر زيت',
      'فلتر هواء',
      'كاوتش',
      'فرامل',
      'بطارية',
    ],
    EntryKind.other: ['غسيل', 'ركنة', 'غرامة', 'أكل'],
  };

  late EntryKind kind = _expenseKinds.contains(widget.existing?.kind)
      ? widget.existing!.kind
      : EntryKind.fuel;
  late final titleCtrl = TextEditingController(text: widget.existing?.note ?? '');
  late final amountCtrl = TextEditingController(
    text: widget.existing == null ? '' : '${widget.existing!.amount}',
  );
  String? err;

  @override
  void dispose() {
    titleCtrl.dispose();
    amountCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final a = int.tryParse(toLatinDigits(amountCtrl.text.trim())) ?? 0;
    if (a <= 0) {
      setState(() => err = 'اكتب المبلغ');
      return;
    }
    final title =
    titleCtrl.text.trim().isEmpty ? kind.label : titleCtrl.text.trim();
    if (widget.existing == null) {
      widget.ledger.add(widget.day, kind, a, title);
    } else {
      widget.ledger.update(widget.existing!, kind: kind, amount: a, note: title);
    }
    Navigator.pop(context);
  }

  void _delete() {
    if (widget.existing == null) return;
    widget.ledger.remove(widget.existing!);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      16,
      0,
      16,
      16 + MediaQuery.of(context).viewInsets.bottom,
    ),
    child: SingleChildScrollView(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SegmentedButton<EntryKind>(
          segments: [
            for (final k in _expenseKinds)
              ButtonSegment(value: k, label: Text(k.label)),
          ],
          selected: {kind},
          onSelectionChanged: (s) => setState(() => kind = s.first),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          children: [
            for (final q in _quick[kind]!)
              ActionChip(
                label: Text(q),
                onPressed: () => setState(() => titleCtrl.text = q),
              ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: titleCtrl,
          decoration: const InputDecoration(
            labelText: 'البند',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: amountCtrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'المبلغ',
            errorText: err,
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() => err = null),
        ),
        const SizedBox(height: 12),
        Row(children: [
          if (widget.existing != null)
            IconButton(
              tooltip: 'حذف',
              icon: const Icon(Icons.delete),
              onPressed: _delete,
            ),
          Expanded(
            child: FilledButton(
              onPressed: _save,
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('حفظ', style: TextStyle(fontSize: 18)),
              ),
            ),
          ),
        ]),
      ]),
    ),
  );
}