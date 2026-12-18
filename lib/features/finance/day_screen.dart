// One day: its trips, expenses and manual income.
import 'package:flutter/material.dart';

import 'package:microbus/data/ledger.dart';
import 'package:microbus/data/trip_state.dart';
import 'package:microbus/features/finance/expense_sheet.dart';
import 'package:microbus/features/finance/finance_format.dart';
import 'package:microbus/utils/digits.dart';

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
      builder: (_) => ExpenseSheet(ledger, _key, existing),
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
            '${kWeekdays[weekdayColumn(date)]} ${date.day} ${kMonths[date.month - 1]}',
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
                  formatSigned(net),
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    color: netColor(net),
                  ),
                ),
                const SizedBox(height: 4),
                Text('دخل ${formatMoney(inc)}  ·  مصاريف ${formatMoney(exp)}'),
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
                  'الرحلة الحالية لسه شغالة: متحصّل ${formatMoney(trip.paidFares)}. بتتسجل هنا لما تدوس "رحلة جديدة".',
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
              leading: Icon(kindIcon(e.kind)),
              title: Text(e.note.isEmpty ? e.kind.label : e.note),
              subtitle: e.kind == EntryKind.trip
                  ? const Text('رحلة')
                  : Text(e.kind.label),
              trailing: Text(
                '+${formatMoney(e.amount)}',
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
              leading: Icon(kindIcon(e.kind)),
              title: Text(e.note.isEmpty ? e.kind.label : e.note),
              subtitle: Text(e.kind.label),
              trailing: Text(
                '-${formatMoney(e.amount)}',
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
