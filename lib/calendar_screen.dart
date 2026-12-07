import 'package:flutter/material.dart';
import 'ledger.dart';
import 'models.dart';
import 'plate.dart';

const _months = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

// Week starts on Saturday: Sat, Sun, Mon, Tue, Wed, Thu, Fri.
const _letters = ['س', 'ح', 'ن', 'ث', 'ر', 'خ', 'ج'];
const _dayNames = [
  'السبت', 'الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة',
];

// DateTime.weekday: Monday = 1 ... Sunday = 7. Saturday-first index:
int _col(DateTime d) => (d.weekday + 1) % 7;

String _dateLabel(DateTime d) => '${d.day} ${_months[d.month - 1]}';

Color _pos(BuildContext c) => Theme.of(c).brightness == Brightness.dark
    ? Colors.greenAccent.shade200
    : Colors.green.shade800;

Color _neg(BuildContext c) => Theme.of(c).brightness == Brightness.dark
    ? Colors.redAccent.shade100
    : Colors.red.shade700;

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

Widget _statBox(String label, int v, Color c) => Expanded(
      child: Container(
        margin: const EdgeInsets.all(3),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
            color: c.withAlpha(45), borderRadius: BorderRadius.circular(10)),
        child: Column(children: [
          Text(label, style: const TextStyle(fontSize: 12)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('$v',
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ),
        ]),
      ),
    );

// ---------------------------------------------------------------------------
// Month view
// ---------------------------------------------------------------------------
class CalendarScreen extends StatefulWidget {
  final Ledger ledger;
  final TripState trip;
  const CalendarScreen(this.ledger, this.trip, {super.key});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime month =
      DateTime(DateTime.now().year, DateTime.now().month);

  Ledger get l => widget.ledger;

  void _shift(int d) =>
      setState(() => month = DateTime(month.year, month.month + d));

  void _openDay(DateTime date) {
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => DayScreen(l, widget.trip, date)));
  }

  Widget _header() => Row(children: [
        IconButton(
            tooltip: 'الشهر اللي فات',
            icon: const Icon(Icons.arrow_back),
            onPressed: () => _shift(-1)),
        Expanded(
          child: Center(
            child: Text('${_months[month.month - 1]} ${month.year}',
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ),
        ),
        IconButton(
            tooltip: 'الشهر الجاي',
            icon: const Icon(Icons.arrow_forward),
            onPressed: () => _shift(1)),
      ]);

  Widget _cell(int d, Map<int, int> nets) {
    final date = DateTime(month.year, month.month, d);
    final isToday = dayKey(date) == dayKey(DateTime.now());
    final net = nets[d];
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: isToday ? cs.primaryContainer : cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _openDay(date),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('$d',
                style: TextStyle(
                    fontWeight: isToday ? FontWeight.bold : FontWeight.normal)),
            if (net != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('$net',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: net >= 0 ? _pos(context) : _neg(context))),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _grid() {
    final first = DateTime(month.year, month.month, 1);
    final lead = _col(first);
    final days = DateTime(month.year, month.month + 1, 0).day;
    final nets = l.netByDay(month.year, month.month);
    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 0.8,
      children: [
        for (var i = 0; i < lead; i++) const SizedBox(),
        for (var d = 1; d <= days; d++) _cell(d, nets),
      ],
    );
  }

  List<Widget> _breakdown(List<Entry> es) {
    final rows = <Widget>[];
    for (final k in EntryKind.values) {
      final sum = es.where((e) => e.kind == k).fold(0, (t, e) => t + e.amount);
      if (sum == 0) continue;
      rows.add(ListTile(
        dense: true,
        leading: Icon(_iconOf(k)),
        title: Text(k.label),
        trailing: Text('${k.isIncome ? '+' : '-'}$sum',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: k.isIncome ? _pos(context) : _neg(context))),
      ));
    }
    if (rows.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: Text('مفيش حاجة متسجلة في الشهر ده')),
        ),
      ];
    }
    return [
      const Text('تفاصيل الشهر',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ...rows,
    ];
  }

  List<Widget> _maintenance(List<Entry> es) {
    final m = es.where((e) => e.kind == EntryKind.maintenance).toList()
      ..sort((a, b) => a.day.compareTo(b.day));
    if (m.isEmpty) return const [];
    return [
      const SizedBox(height: 12),
      const Text('صيانة الشهر',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      for (final e in m)
        ListTile(
          dense: true,
          leading: const Icon(Icons.build),
          title: Text(e.note.isEmpty ? 'صيانة' : e.note),
          subtitle: Text(_dateLabel(parseDayKey(e.day))),
          trailing: Text('${e.amount}'),
          onTap: () => _openDay(parseDayKey(e.day)),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: l,
        builder: (context, _) {
          final es = l.forMonth(month.year, month.month);
          final inc = sumIncome(es);
          final exp = sumExpense(es);
          final net = inc - exp;
          return Scaffold(
            appBar: AppBar(title: const Text('التقويم والمصروفات')),
            body: ListView(padding: const EdgeInsets.all(12), children: [
              _header(),
              Row(children: [
                _statBox('الدخل', inc, _pos(context)),
                _statBox('المصروفات', exp, _neg(context)),
                _statBox('الصافي', net, net >= 0 ? _pos(context) : _neg(context)),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                for (final x in _letters)
                  Expanded(
                    child: Center(
                      child: Text(x,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
              ]),
              _grid(),
              const SizedBox(height: 12),
              ..._breakdown(es),
              ..._maintenance(es),
            ]),
          );
        },
      );
}

// ---------------------------------------------------------------------------
// Day view: totals, today's trips, manual income, fuel, maintenance, expenses
// ---------------------------------------------------------------------------
class DayScreen extends StatelessWidget {
  final Ledger ledger;
  final TripState trip;
  final DateTime date;
  const DayScreen(this.ledger, this.trip, this.date, {super.key});

  String get _key => dayKey(date);
  bool get _isToday => _key == dayKey(DateTime.now());

  void _add(BuildContext context, EntryKind k) => showDialog<void>(
      context: context,
      builder: (_) => _EntryDialog(ledger, _key, kind: k));

  void _edit(BuildContext context, Entry e) => showDialog<void>(
      context: context,
      builder: (_) => _EntryDialog(ledger, _key, edit: e));

  Future<void> _confirmDelete(BuildContext context, Entry e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف البند ده؟'),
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
    if (ok == true) ledger.remove(e);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: ledger,
        builder: (context, _) {
          final es = ledger.forDay(_key);
          final inc = sumIncome(es);
          final exp = sumExpense(es);
          final net = inc - exp;
          final cs = Theme.of(context).colorScheme;
          return Scaffold(
            appBar: AppBar(
                title: Text('${_dayNames[_col(date)]} ${_dateLabel(date)}')),
            body: ListView(padding: const EdgeInsets.all(12), children: [
              Row(children: [
                _statBox('الدخل', inc, _pos(context)),
                _statBox('المصروفات', exp, _neg(context)),
                _statBox('الصافي', net, net >= 0 ? _pos(context) : _neg(context)),
              ]),
              if (_isToday && trip.paidFares > 0)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(
                        'الرحلة الحالية لسه شغالة: متحصّل ${trip.paidFares}. بتتسجل هنا لما تدوس "رحلة جديدة".'),
                  ),
                ),
              const SizedBox(height: 8),
              const Text('إضافة',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final k in const [
                  EntryKind.income,
                  EntryKind.fuel,
                  EntryKind.maintenance,
                  EntryKind.other,
                ])
                  FilledButton.tonalIcon(
                    onPressed: () => _add(context, k),
                    icon: Icon(_iconOf(k)),
                    label: Text(k.label),
                  ),
              ]),
              const SizedBox(height: 16),
              const Text('حركات اليوم',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              if (es.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('مفيش حاجة متسجلة في اليوم ده')),
                ),
              for (final e in es)
                Card(
                  elevation: 0,
                  color: cs.surfaceContainerHighest,
                  child: ListTile(
                    leading: Icon(_iconOf(e.kind)),
                    title: Text(e.note.isEmpty ? e.kind.label : e.note),
                    subtitle: e.note.isEmpty ? null : Text(e.kind.label),
                    onTap: () => _edit(context, e),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('${e.kind.isIncome ? '+' : '-'}${e.amount}',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: e.kind.isIncome
                                  ? _pos(context)
                                  : _neg(context))),
                      IconButton(
                          tooltip: 'حذف',
                          icon: const Icon(Icons.delete),
                          onPressed: () => _confirmDelete(context, e)),
                    ]),
                  ),
                ),
            ]),
          );
        },
      );
}

// Add / edit one entry (amount + short note). Owns its controllers.
class _EntryDialog extends StatefulWidget {
  final Ledger ledger;
  final String day;
  final Entry? edit;
  final EntryKind? kind;
  const _EntryDialog(this.ledger, this.day, {this.edit, this.kind});
  @override
  State<_EntryDialog> createState() => _EntryDialogState();
}

class _EntryDialogState extends State<_EntryDialog> {
  late EntryKind kind = widget.edit?.kind ?? widget.kind ?? EntryKind.income;
  late final TextEditingController amount = TextEditingController(
      text: widget.edit == null ? '' : '${widget.edit!.amount}');
  late final TextEditingController note =
      TextEditingController(text: widget.edit?.note ?? '');
  String? error;

  @override
  void dispose() {
    amount.dispose();
    note.dispose();
    super.dispose();
  }

  String get _hint {
    switch (kind) {
      case EntryKind.maintenance:
        return 'مثلًا: غيّرت زيت وفلتر';
      case EntryKind.fuel:
        return 'مثلًا: بنزين 92';
      case EntryKind.income:
        return 'مثلًا: توصيلة خاصة';
      case EntryKind.other:
        return 'مثلًا: غسيل العربية';
      case EntryKind.trip:
        return 'ملاحظة';
    }
  }

  void _save() {
    final v = int.tryParse(toLatinDigits(amount.text.trim()));
    if (v == null || v <= 0) {
      setState(() => error = 'اكتب مبلغ صحيح');
      return;
    }
    final e = widget.edit;
    if (e == null) {
      widget.ledger.add(widget.day, kind, v, note.text.trim());
    } else {
      widget.ledger.update(e, kind: kind, amount: v, note: note.text.trim());
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final kinds = widget.edit?.kind == EntryKind.trip
        ? const [EntryKind.trip]
        : const [
            EntryKind.income,
            EntryKind.fuel,
            EntryKind.maintenance,
            EntryKind.other,
          ];
    return AlertDialog(
      title: Text(widget.edit == null ? 'إضافة بند' : 'تعديل البند'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Wrap(spacing: 6, children: [
            for (final k in kinds)
              ChoiceChip(
                label: Text(k.label),
                selected: kind == k,
                onSelected: (_) => setState(() => kind = k),
              ),
          ]),
          const SizedBox(height: 12),
          TextField(
            controller: amount,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
                labelText: 'المبلغ',
                errorText: error,
                border: const OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: note,
            decoration: InputDecoration(
                labelText: 'ملاحظة (اختياري)',
                hintText: _hint,
                border: const OutlineInputBorder()),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء')),
        FilledButton(onPressed: _save, child: const Text('حفظ')),
      ],
    );
  }
}
