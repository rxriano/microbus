import 'package:flutter/material.dart';
import 'about.dart';
import 'auth.dart';
import 'profile.dart';
import 'validators.dart';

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
  // Came from guest mode: name and phone are already known.
  bool fromGuest = false;

  @override
  void initState() {
    super.initState();
    final a = widget.auth;
    if (a.openSignUp) {
      a.openSignUp = false;
      fromGuest = true;
      signUp = true;
      role = Role.driver; // guest data is driver data
      final (f, l) = AuthController.splitName(a.store.driverName);
      first.text = f;
      last.text = l;
      phone.text = a.store.phone;
    }
  }

  @override
  void dispose() {
    for (final c in [first, last, email, phone, pass, pass2]) {
      c.dispose();
    }
    super.dispose();
  }

  // true = add the guest records to the account, false = keep them as a
  // guest's, null = cancel.
  Future<bool?> _askGuestData(int n) => showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('فيه بيانات من وضع الضيف'),
          content: Text(
              'عندك $n حركة (رحلات ومصروفات) اتسجّلت وإنت ضيف على الموبايل ده. تضيفها للحساب اللي هتدخل بيه؟'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('لا، سيبها للضيف')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('أضيفها للحساب')),
          ],
        ),
      );

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final a = widget.auth;
    var moveGuest = true;
    if (!signUp && a.hasGuestData) {
      final c = await _askGuestData(a.guestCount);
      if (c == null || !mounted) return;
      moveGuest = c;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final err = signUp
        ? await a.signUp(
            role: role,
            first: first.text.trim(),
            last: last.text.trim(),
            email: email.text,
            password: pass.text,
            phone: toLatinDigits(phone.text.trim()),
          )
        : await a.signIn(email.text, pass.text, moveGuest: moveGuest);
    if (!mounted) return; // on success the gate replaces this screen
    setState(() {
      busy = false;
      error = err;
    });
  }

  Future<void> _forgot() async {
    final id = email.text.trim();
    final m = ScaffoldMessenger.of(context);
    if (id.isEmpty) {
      m.showSnackBar(const SnackBar(
          content: Text('اكتب الإيميل أو اسم المستخدم الأول')));
      return;
    }
    setState(() => busy = true);
    final err = await widget.auth.resetPassword(id);
    if (!mounted) return;
    setState(() => busy = false);
    m.showSnackBar(SnackBar(
        content: Text(err ??
            'بعتنالك رسالة على الإيميل تغيّر منها الباسورد (بص في الـ Spam كمان)')));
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
                  if (signUp && fromGuest) ...[
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(children: [
                          const Icon(Icons.cloud_upload_outlined),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                                'هننقل بياناتك الحالية للحساب الجديد. اكتب الإيميل والباسورد بس.'),
                          ),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (signUp && !fromGuest) ...[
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
                  ],
                  if (signUp) ...[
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
                          validator: fromGuest ? null : _required,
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
                    autofocus: fromGuest,
                    keyboardType: TextInputType.emailAddress,
                    textDirection: TextDirection.ltr,
                    onChanged: (_) {
                      if (signUp) setState(() {});
                    },
                    validator: (v) {
                      final t = (v ?? '').trim();
                      if (!signUp) return t.isEmpty ? 'مطلوب' : null;
                      return emailError(t);
                    },
                    decoration: InputDecoration(
                        labelText: signUp ? 'الإيميل' : 'الإيميل أو اسم المستخدم',
                        border: const OutlineInputBorder()),
                  ),
                  if (signUp && emailSuggestion(email.text) != null)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: () => setState(
                            () => email.text = emailSuggestion(email.text)!),
                        child: Text('تقصد ${emailSuggestion(email.text)}؟',
                            textDirection: TextDirection.ltr),
                      ),
                    ),
                  if (signUp && email.text.contains('@'))
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                            'اسم المستخدم: ${AuthController.defaultUsername(email.text)}',
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(fontSize: 12)),
                      ),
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
                    onChanged: (_) {
                      if (signUp) setState(() {});
                    },
                    validator: (v) {
                      final t = v ?? '';
                      if (t.isEmpty) return 'مطلوب';
                      if (!signUp) return null; // old passwords still work
                      return passwordProblem(t,
                          username:
                              AuthController.defaultUsername(email.text));
                    },
                    decoration: InputDecoration(
                      labelText: 'الباسورد',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => hide = !hide),
                      ),
                    ),
                  ),
                  if (signUp) PasswordChecklist(pass.text),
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
                      onPressed: busy ? null : _submit,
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
                        onPressed: busy ? null : _forgot,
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
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const PrivacyScreen())),
                    child: const Text('سياسة الخصوصية'),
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
