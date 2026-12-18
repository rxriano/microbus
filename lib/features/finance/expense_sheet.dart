// Bottom sheet to add or edit an expense.
import 'package:flutter/material.dart';

import 'package:microbus/data/ledger.dart';
import 'package:microbus/utils/digits.dart';

// ---------------------------------------------------------------------------
// Add / edit expense sheet
// ---------------------------------------------------------------------------
class ExpenseSheet extends StatefulWidget {
  final Ledger ledger;
  final String day;
  final Entry? existing;
  const ExpenseSheet(this.ledger, this.day, this.existing, {super.key});

  @override
  State<ExpenseSheet> createState() => _ExpenseSheetState();
}

class _ExpenseSheetState extends State<ExpenseSheet> {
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
