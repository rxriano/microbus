// The main screen: cabin seats, trip summary and controls.
import 'package:flutter/material.dart';

import 'package:microbus/auth/auth_controller.dart';
import 'package:microbus/data/app_store.dart';
import 'package:microbus/data/trip_state.dart';
import 'package:microbus/data/vehicle_layout.dart';
import 'package:microbus/features/finance/calendar_screen.dart';
import 'package:microbus/features/settings/profile_screen.dart';
import 'package:microbus/features/settings/settings_screen.dart';
import 'package:microbus/features/trip/pay_sheet.dart';
import 'package:microbus/widgets/avatar_view.dart';
import 'package:microbus/widgets/plate_view.dart';

class TripScreen extends StatefulWidget {
  final AppStore store;
  final TripState trip;
  final AuthController auth;
  const TripScreen(this.store, this.trip, this.auth, {super.key});
  @override
  State<TripScreen> createState() => _TripScreenState();
}

class _TripScreenState extends State<TripScreen> {
  TripState get s => widget.trip;

  @override
  void initState() {
    super.initState();
    // Signed in with a password that breaks today's rules: suggest changing it.
    if (widget.auth.consumeWeakNudge()) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _weakPasswordNudge());
    }
  }

  Future<void> _weakPasswordNudge() async {
    if (!mounted) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('باسوردك ضعيف'),
        content: const Text(
            'الباسورد الحالي سهل التخمين. غيّره لواحد أقوى: 8 حروف على الأقل وفيه حرف إنجليزي ورقم.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('بعدين')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('غيّر الباسورد')),
        ],
      ),
    );
    if (go == true && mounted) {
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => ProfileScreen(widget.store, widget.auth)));
    }
  }
  bool get dark => Theme.of(context).brightness == Brightness.dark;

  Color _color(int seat) {
    if (s.arrived(seat)) return Colors.red.shade500; // whole square turns red
    switch (s.status(seat)) {
      case SeatStatus.empty:
        return dark ? Colors.grey.shade800 : Colors.grey.shade300;
      case SeatStatus.boarded:
        return Colors.blue.shade400;
      case SeatStatus.awaitingChange:
        return Colors.amber.shade600;
      case SeatStatus.settled:
        return Colors.green.shade500;
    }
  }

  void _onSeat(int n) {
    if (!s.running) {
      s.toggleLoading(n);
      return;
    }
    switch (s.status(n)) {
      case SeatStatus.empty:
        s.board(n);
      case SeatStatus.boarded:
        s.toggleSelect(n);
      default:
        _seatActions(n);
    }
  }

  void _seatActions(int n) {
    if (s.status(n) == SeatStatus.empty) return;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (s.status(n) == SeatStatus.awaitingChange)
            ListTile(
              leading: const Icon(Icons.check_circle),
              title: const Text('تم تسليم الباقي'),
              onTap: () {
                s.deliverChange(n);
                Navigator.pop(ctx);
              },
            ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('نزّل الراكب (يفضّي الكرسي)'),
            onTap: () {
              s.alight(n);
              Navigator.pop(ctx);
            },
          ),
        ]),
      ),
    );
  }

  Widget _seat(int n) {
    final r = s.active(n);
    final empty = s.status(n) == SeatStatus.empty;
    final fg = (empty && dark) ? Colors.white : Colors.black87;
    final badge = s.changeBadge(n);
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Material(
        color: _color(n),
        elevation: 2,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _onSeat(n),
          onLongPress: s.running ? () => _seatActions(n) : null,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: s.selected.contains(n)
                      ? (dark ? Colors.white : Colors.black)
                      : Colors.transparent,
                  width: 4),
            ),
            alignment: Alignment.center,
            child: DefaultTextStyle(
              style: TextStyle(color: fg),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('$n', style: const TextStyle(fontWeight: FontWeight.bold)),
                if (r?.dest != null)
                  Text(r!.dest!,
                      style: const TextStyle(fontSize: 12),
                      textAlign: TextAlign.center),
                if (s.arrived(n))
                  const Text('وصل',
                      style:
                          TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                if (s.groupLabel(n) != null)
                  Text(s.groupLabel(n)!, style: const TextStyle(fontSize: 10)),
                if (badge != null)
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8)),
                    child: Text(badge,
                        style:
                            const TextStyle(fontSize: 11, color: Colors.black)),
                  ),
              ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cabin() => Directionality(
        textDirection: TextDirection.ltr, // keep the driver on the left
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade600, width: 3),
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(children: [
            Container(
              height: 14,
              margin: const EdgeInsets.fromLTRB(24, 0, 24, 6),
              decoration: BoxDecoration(
                  color: Colors.blueGrey.withAlpha(60),
                  borderRadius: BorderRadius.circular(10)),
            ),
            for (final row in kHiace)
              Expanded(
                child: Row(children: [
                  for (final n in row)
                    Expanded(
                      flex: n == 0 ? 1 : 2,
                      child: n == 0
                          ? const SizedBox()
                          : n == -1
                              ? const Center(
                                  child: Icon(Icons.sports_motorsports,
                                      size: 36, color: Colors.grey))
                              : _seat(n),
                    ),
                ]),
              ),
          ]),
        ),
      );

  Widget _stat(String label, int v, Color c) => Expanded(
        child: Container(
          margin: const EdgeInsets.all(3),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
              color: c.withAlpha(45), borderRadius: BorderRadius.circular(10)),
          child: Column(children: [
            Text(label, style: const TextStyle(fontSize: 12)),
            Text('$v',
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          ]),
        ),
      );

  Widget _summary() => Card(
        elevation: 0,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(children: [
          if (widget.store.driverName.isNotEmpty ||
              widget.store.plateLetters.isNotEmpty ||
              widget.store.plateDigits.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                PlateView(
                    letters: widget.store.plateLetters,
                    digits: widget.store.plateDigits,
                    scale: 0.6),
                const SizedBox(width: 10),
                Text(widget.store.driverName,
                    style: const TextStyle(fontSize: 16)),
              ]),
            ),
          Text(
            s.running
                ? 'المحطة الحالية: ${s.stations[s.current]}'
                : 'وضع التحميل',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          Row(children: [
            _stat('إجمالي اليوم', s.todayTotal, Colors.indigo),
            _stat('اتحصّل (معاك)', s.cashInHand, Colors.green),
            _stat('الباقي (عليك)', s.pendingChange, Colors.red),
          ]),
          if (s.remaining > 0)
            Text('لسه ما اتدفعش: ${s.remaining}',
                style: const TextStyle(fontSize: 13)),
        ]),
        ),
      );

  Future<void> _pickStation() async {
    final i = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('اختر المحطة'),
        children: [
          for (var i = 0; i < s.stations.length; i++)
            SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, i),
                child: Text(s.stations[i])),
        ],
      ),
    );
    if (i != null) s.goTo(i);
  }

  void _openSettings() {
    Navigator.push(context,
        MaterialPageRoute(
            builder: (_) => SettingsScreen(widget.store, s, widget.auth)));
  }

  Widget _notReady() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.alt_route, size: 56),
            const SizedBox(height: 12),
            Text('خط "${s.line.name}" محتاج محطتين على الأقل',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: const Icon(Icons.settings),
              label: const Text('افتح الإعدادات'),
              onPressed: _openSettings,
            ),
          ]),
        ),
      );

  // On the last station the main button ends the trip, after asking.
  Future<void> _endTrip() async {
    final change = s.pendingChange;
    final unpaid = s.remaining;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إنهاء الرحلة؟'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('هتتسجل الرحلة في التقويم بـ ${s.paidFares} جنيه.'),
            if (change > 0) Text('لسه عليك باقي $change للركاب.'),
            if (unpaid > 0) Text('فيه $unpaid لسه ما اتدفعوش.'),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('موافق')),
        ],
      ),
    );
    if (ok == true) s.newTrip();
  }

  Future<void> _alightArrived() async {
    final n = s.arrivedSeats.length;
    final unpaid = s.arrivedUnpaid;
    final change = s.arrivedChange;
    if (unpaid == 0 && change == 0) {
      s.alightArrived();
      return;
    }
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('نزّل $n راكب؟'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (unpaid > 0)
              Text('$unpaid منهم لسه ما دفعوش، وفلوسهم هتفضل في "المتبقي".'),
            if (change > 0) Text('باقي لهم $change لسه ما اتسلّمش.'),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          if (change > 0)
            FilledButton.tonal(
                onPressed: () => Navigator.pop(ctx, 'paid'),
                child: const Text('سلّمت الباقي ونزّلهم')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, 'go'),
              child: Text(change > 0 ? 'نزّلهم من غير تسليم' : 'نزّلهم')),
        ],
      ),
    );
    if (choice == 'paid') s.alightArrived(deliverChange: true);
    if (choice == 'go') s.alightArrived();
  }

  Widget _alightButton() {
    final n = s.arrivedSeats.length;
    final change = s.arrivedChange;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: Colors.red.shade600,
              foregroundColor: Colors.white),
          onPressed: _alightArrived,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.logout),
                const SizedBox(width: 8),
                Text('نزّل اللي وصلوا ($n)'),
              ]),
              if (change > 0)
                Text('فيهم باقي $change', style: const TextStyle(fontSize: 12)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _controls() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: s.running
            ? Column(mainAxisSize: MainAxisSize.min, children: [
                if (s.selected.isNotEmpty)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.payments),
                      label: Text('دفع / تحديد وجهة (${s.selected.length})'),
                      onPressed: () => showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        showDragHandle: true,
                        builder: (_) => PaySheet(s),
                      ),
                    ),
                  )
                else if (s.arrivedSeats.isNotEmpty)
                  _alightButton(),
                Row(children: [
                  FilledButton.tonal(
                      onPressed:
                          s.current > 0 ? () => s.goTo(s.current - 1) : null,
                      child: const Text('السابقة')),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      style: s.atLastStation
                          ? FilledButton.styleFrom(
                              backgroundColor: Colors.red.shade600,
                              foregroundColor: Colors.white)
                          : null,
                      onPressed: s.atLastStation
                          ? _endTrip
                          : () => s.goTo(s.current + 1),
                      onLongPress: _pickStation,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                            s.atLastStation ? 'إنهاء الرحلة' : 'المحطة الجاية',
                            style: const TextStyle(fontSize: 18)),
                      ),
                    ),
                  ),
                ]),
              ])
            : Row(children: [
                FilledButton.tonal(
                    onPressed: () => s.fillAll(kHiace),
                    child: const Text('العربية مليانة')),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: s.occupied > 0 ? s.depart : null,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text('تحرّك', style: TextStyle(fontSize: 18)),
                    ),
                  ),
                ),
              ]),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([s, widget.store, s.ledger]),
        builder: (context, _) => Scaffold(
          appBar: AppBar(
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => ProfileScreen(widget.store, widget.auth))),
                child: AvatarView(photoB64: widget.store.photoB64, radius: 18),
              ),
            ),
            title: Text(s.ready
                ? '${s.stations.first} إلى ${s.stations.last}'
                : s.line.name),
            actions: [
              IconButton(
                tooltip: 'التقويم والمصروفات',
                icon: const Icon(Icons.calendar_month),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CalendarScreen(s.ledger, s),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'الوضع الداكن',
                icon: Icon(widget.store.dark ? Icons.light_mode : Icons.dark_mode),
                onPressed: () => widget.store.setDark(!widget.store.dark),
              ),
              IconButton(
                  tooltip: 'الإعدادات',
                  icon: const Icon(Icons.settings),
                  onPressed: _openSettings),
              PopupMenuButton<String>(
                onSelected: (v) => s.newTrip(reverse: v == 'rev'),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'new', child: Text('رحلة جديدة')),
                  PopupMenuItem(
                      value: 'rev', child: Text('رحلة جديدة (اقلب الاتجاه)')),
                ],
              ),
            ],
          ),
          body: s.ready
              ? Column(children: [
                  _summary(),
                  Expanded(child: _cabin()),
                  _controls(),
                ])
              : _notReady(),
        ),
      );
}
