import 'package:flutter/material.dart';
import 'auth.dart';
import 'profile.dart';

class AuthScreen extends StatefulWidget {
  final AuthController auth;
  const AuthScreen(this.auth, {super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final first = TextEditingController();
  final last = TextEditingController();
  final email = TextEditingController();
  final phone = TextEditingController();
  final pass = TextEditingController();
  final pass2 = TextEditingController();
  bool signUp = false;
  Role role = Role.driver;
  bool busy = false;
  bool hide = true;
  String? error;

  @override
  void dispose() {
    for (final c in [first, last, email, phone, pass, pass2]) {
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
    final a = widget.auth;
    final err = signUp
        ? await a.signUp(
            role: role,
            first: first.text.trim(),
            last: last.text.trim(),
            email: email.text,
            password: pass.text,
            phone: toLatinDigits(phone.text.trim()),
          )
        : await a.signIn(email.text, pass.text);
    if (!mounted) return; // on success the gate replaces this screen
    setState(() {
      busy = false;
      error = err;
    });
  }

  Future<void> _forgot() async {
    final e = email.text.trim();
    if (!e.contains('@')) {
      setState(() => error = 'اكتب إيميلك الأول');
      return;
    }
    final err = await widget.auth.resetPassword(e);
    if (!mounted) return;
    if (err != null) {
      setState(() => error = err);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('بعتنالك رابط لتغيير الباسورد على إيميلك')));
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'مطلوب' : null;

  @override
  Widget build(BuildContext context) {
    final a = widget.auth;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: Column(children: [
                  const Icon(Icons.airport_shuttle, size: 56),
                  const SizedBox(height: 4),
                  const Text('microbus',
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  if (!a.firebaseReady)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: Text(
                            'الحسابات لسه ما اتفعّلتش على التطبيق ده. تقدر تكمّل كضيف.'),
                      ),
                    ),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('تسجيل الدخول')),
                      ButtonSegment(value: true, label: Text('إنشاء حساب')),
                    ],
                    selected: {signUp},
                    onSelectionChanged: (s) => setState(() {
                      signUp = s.first;
                      error = null;
                    }),
                  ),
                  const SizedBox(height: 16),
                  if (signUp) ...[
                    SegmentedButton<Role>(
                      segments: const [
                        ButtonSegment(
                            value: Role.driver,
                            icon: Icon(Icons.airport_shuttle),
                            label: Text('سواق')),
                        ButtonSegment(
                            value: Role.customer,
                            icon: Icon(Icons.person),
                            label: Text('زبون')),
                      ],
                      selected: {role},
                      onSelectionChanged: (s) => setState(() => role = s.first),
                    ),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: TextFormField(
                          controller: first,
                          validator: _required,
                          decoration: const InputDecoration(
                              labelText: 'الاسم الأول',
                              border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: last,
                          validator: _required,
                          decoration: const InputDecoration(
                              labelText: 'الاسم التاني',
                              border: OutlineInputBorder()),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    textDirection: TextDirection.ltr,
                    validator: (v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                            .hasMatch((v ?? '').trim())
                        ? null
                        : 'اكتب إيميل صحيح',
                    decoration: const InputDecoration(
                        labelText: 'الإيميل', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  if (signUp) ...[
                    TextFormField(
                      controller: phone,
                      keyboardType: TextInputType.phone,
                      validator: (v) {
                        final t = toLatinDigits((v ?? '').trim());
                        if (t.isEmpty) return null;
                        return RegExp(r'^01\d{9}$').hasMatch(t)
                            ? null
                            : 'رقم غير صحيح (11 رقم يبدأ بـ 01)';
                      },
                      decoration: const InputDecoration(
                          labelText: 'رقم التليفون (اختياري)',
                          border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: pass,
                    obscureText: hide,
                    textDirection: TextDirection.ltr,
                    validator: (v) => signUp && (v ?? '').length < 8
                        ? '8 حروف على الأقل'
                        : ((v ?? '').isEmpty ? 'مطلوب' : null),
                    decoration: InputDecoration(
                      labelText: 'الباسورد',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => hide = !hide),
                      ),
                    ),
                  ),
                  if (signUp) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: pass2,
                      obscureText: hide,
                      textDirection: TextDirection.ltr,
                      validator: (v) => v != pass.text ? 'مش متطابق' : null,
                      decoration: const InputDecoration(
                          labelText: 'تأكيد الباسورد',
                          border: OutlineInputBorder()),
                    ),
                  ],
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                    ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: (busy || !a.firebaseReady) ? null : _submit,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2))
                            : Text(signUp ? 'إنشاء الحساب' : 'دخول',
                                style: const TextStyle(fontSize: 18)),
                      ),
                    ),
                  ),
                  if (!signUp)
                    TextButton(
                        onPressed: a.firebaseReady ? _forgot : null,
                        child: const Text('نسيت الباسورد؟')),
                  const SizedBox(height: 8),
                  const Divider(),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: busy ? null : a.continueAsGuest,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text('المتابعة كضيف'),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CustomerSoonScreen extends StatelessWidget {
  final AuthController auth;
  const CustomerSoonScreen(this.auth, {super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('microbus')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.hourglass_top, size: 64),
              const SizedBox(height: 16),
              Text('أهلاً ${auth.displayName}',
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('تطبيق الزبون قريباً',
                  style: TextStyle(fontSize: 18)),
              const SizedBox(height: 24),
              FilledButton.tonalIcon(
                icon: const Icon(Icons.logout),
                label: const Text('تسجيل الخروج'),
                onPressed: auth.signOut,
              ),
            ]),
          ),
        ),
      );
}
