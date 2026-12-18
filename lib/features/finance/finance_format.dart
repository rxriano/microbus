// Shared formatting helpers for the finance screens.
import 'package:flutter/material.dart';

import 'package:microbus/data/ledger.dart';

const kMonths = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

// Week starts on Saturday (as in Egypt).
const kWeekdays = ['سبت', 'أحد', 'اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة'];

String formatMoney(int n) => n
    .toString()
    .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');

String formatSigned(int n) => n > 0 ? '+${formatMoney(n)}' : formatMoney(n);

int weekdayColumn(DateTime d) => (d.weekday + 1) % 7; // Saturday = 0

Color netColor(int n) => n > 0
    ? Colors.green.shade600
    : (n < 0 ? Colors.red.shade600 : Colors.grey);

IconData kindIcon(EntryKind k) {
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
