// Delete-account flow: password, slide to the end, second confirmation.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:microbus/auth/auth_controller.dart';

// Asks for the password, then deletes the account and all its data.
class DeleteAccountDialog extends StatefulWidget {
  final AuthController auth;
  const DeleteAccountDialog(this.auth, {super.key});
  @override
  State<DeleteAccountDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<DeleteAccountDialog> {
  final pass = TextEditingController();
  bool hide = true;
  bool busy = false;
  String? error;
  double slide = 0; // 1 = dragged all the way: armed

  bool get armed => slide >= 1;

  @override
  void dispose() {
    pass.dispose();
    super.dispose();
  }

  void _onSlide(double v) {
    final wasArmed = armed;
    setState(() => slide = v >= 0.97 ? 1.0 : v);
    if (!wasArmed && armed) HapticFeedback.mediumImpact();
  }

  // Let go before the end and it goes back: the slider must be taken all the way.
  void _onSlideEnd(double _) {
    if (!armed) setState(() => slide = 0);
  }

  Future<void> _go() async {
    if (pass.text.isEmpty) {
      setState(() => error = 'اكتب الباسورد');
      return;
    }
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('متأكد 100%؟'),
        content: const Text(
            'بعد الحذف مفيش أي طريقة ترجّع الحساب أو بياناتك.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('لأ، إلغاء')),
          FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(ctx).colorScheme.error,
                  foregroundColor: Theme.of(ctx).colorScheme.onError),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('أيوه، احذف')),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    final err = await widget.auth.deleteAccount(pass.text);
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      busy = false;
      error = err;
      slide = 0; // take it all the way again
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = armed ? Colors.red : cs.primary;
    return AlertDialog(
      title: const Text('حذف الحساب نهائيًا؟'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text(
              'هيتمسح من السحابة ومن الموبايل ده: حسابك واسم المستخدم والصورة والإعدادات وكل رحلاتك ومصروفاتك. مفيش رجوع.'),
          const SizedBox(height: 12),
          TextField(
            controller: pass,
            obscureText: hide,
            enabled: !busy,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: 'الباسورد (للتأكيد)',
              border: const OutlineInputBorder(),
              errorText: error,
              suffixIcon: IconButton(
                icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => hide = !hide),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(armed ? 'تمام ✓ اضغط متابعة' : 'اسحب الشريط لآخره للتأكيد',
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: armed ? c : null)),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: c,
              thumbColor: c,
              inactiveTrackColor: c.withAlpha(60),
              overlayColor: c.withAlpha(30),
            ),
            child: Slider(
              value: slide,
              onChanged: busy ? null : _onSlide,
              onChangeEnd: busy ? null : _onSlideEnd,
            ),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: busy ? null : () => Navigator.pop(context, false),
            child: const Text('إلغاء')),
        FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: cs.error, foregroundColor: cs.onError),
            onPressed: (busy || !armed) ? null : _go,
            child: busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('متابعة')),
      ],
    );
  }
}
