// The email row of the profile, with its confirmation status.
import 'package:flutter/material.dart';

import 'package:microbus/auth/auth_controller.dart';

// The email, and whether it was confirmed (the link Firebase mails after sign-up).
class EmailTile extends StatefulWidget {
  final AuthController auth;
  const EmailTile(this.auth, {super.key});
  @override
  State<EmailTile> createState() => _EmailTileState();
}

class _EmailTileState extends State<EmailTile> {
  bool _busy = false;
  String? _msg;

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _msg = null;
    });
    final err = await widget.auth.sendVerification();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _msg = err ?? 'بعتنالك رسالة التأكيد (بص في الـ Spam كمان)';
    });
  }

  Future<void> _check() async {
    setState(() {
      _busy = true;
      _msg = null;
    });
    final ok = await widget.auth.refreshVerified();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _msg = ok ? null : 'لسه ما اتأكدش. افتح الرابط اللي في الرسالة وجرّب تاني';
    });
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.auth;
    final ok = a.emailVerified;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading:
            Icon(ok ? Icons.mark_email_read_outlined : Icons.email_outlined),
        title: Text(a.email, textDirection: TextDirection.ltr),
        subtitle: Text(ok ? 'الإيميل متأكد ✓' : 'الإيميل لسه ما اتأكدش'),
      ),
      if (!ok)
        Wrap(spacing: 8, children: [
          TextButton(
              onPressed: _busy ? null : _send,
              child: const Text('ابعت رسالة التأكيد')),
          TextButton(
              onPressed: _busy ? null : _check,
              child: const Text('أنا أكدته')),
        ]),
      if (_msg != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(_msg!, style: const TextStyle(fontSize: 12)),
        ),
    ]);
  }
}
