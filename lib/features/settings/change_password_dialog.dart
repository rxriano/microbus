// Dialog to change the password.
import 'package:flutter/material.dart';

import 'package:microbus/auth/auth_controller.dart';
import 'package:microbus/auth/validators.dart';

// Asks for the current password, then the new one twice.
class ChangePasswordDialog extends StatefulWidget {
  final AuthController auth;
  const ChangePasswordDialog(this.auth, {super.key});
  @override
  State<ChangePasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<ChangePasswordDialog> {
  final _form = GlobalKey<FormState>();
  final old = TextEditingController();
  final pass = TextEditingController();
  final pass2 = TextEditingController();
  bool hide = true;
  bool busy = false;
  String? error;

  @override
  void dispose() {
    for (final c in [old, pass, pass2]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    final err = await widget.auth.changePassword(old.text, pass.text);
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      busy = false;
      error = err;
    });
  }

  Widget _field(TextEditingController c, String label,
          String? Function(String?) validator,
          {void Function(String)? onChanged}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: c,
          obscureText: hide,
          textDirection: TextDirection.ltr,
          onChanged: onChanged,
          validator: validator,
          decoration: InputDecoration(
              labelText: label, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('تغيير الباسورد'),
        content: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _field(old, 'الباسورد الحالي',
                  (v) => (v ?? '').isEmpty ? 'مطلوب' : null),
              _field(
                  pass,
                  'الباسورد الجديد',
                  (v) => passwordProblem(v ?? '',
                      username: widget.auth.username),
                  onChanged: (_) => setState(() {})),
              PasswordChecklist(pass.text),
              const SizedBox(height: 12),
              _field(pass2, 'تأكيد الباسورد الجديد',
                  (v) => v != pass.text ? 'مش متطابق' : null),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
                  label: Text(hide ? 'إظهار' : 'إخفاء'),
                  onPressed: () => setState(() => hide = !hide),
                ),
              ),
              if (error != null)
                Text(error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: busy ? null : () => Navigator.pop(context, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: busy ? null : _submit,
              child: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('تغيير')),
        ],
      );
}
