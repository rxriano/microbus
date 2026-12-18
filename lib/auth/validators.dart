// Password and email rules (used at sign-up and when changing the password).
import 'package:flutter/material.dart';

// Rules for NEW passwords (sign-up and change password) and for emails.
// Signing in never checks them, so old accounts keep working.
// Keep the three rules in step with Firebase Console -> Authentication ->
// Settings -> Password policy (Require mode, "force upgrade on sign-in" off).

const kMinPassword = 8;

class PasswordRule {
  final String label;
  final bool ok;
  const PasswordRule(this.label, this.ok);
}

List<PasswordRule> passwordRules(String p) => [
      PasswordRule('$kMinPassword حروف أو أكتر', p.length >= kMinPassword),
      PasswordRule('حرف إنجليزي صغير (a-z)', RegExp(r'[a-z]').hasMatch(p)),
      PasswordRule('رقم واحد على الأقل', RegExp(r'[0-9]').hasMatch(p)),
    ];

const _common = {
  'password1', 'password12', 'password123', 'password1234', 'qwerty123',
  'qwerty1234', 'qwertyuiop1', 'abc12345', 'abcd1234', 'abc123456',
  'admin123', 'admin1234', 'welcome1', 'welcome123', 'letmein123',
  'iloveyou1', 'iloveyou123', '1q2w3e4r', '1qaz2wsx', 'a1234567',
  'a12345678', 'test1234', 'user1234', 'login123', 'master123',
  'asd12345', 'zxcvbnm123', 'passw0rd', 'p@ssw0rd', 'mohamed123',
  'ahmed123', 'egypt123', 'cairo123',
};

// null = fine. Otherwise the message to show.
String? passwordProblem(String p, {String username = ''}) {
  for (final r in passwordRules(p)) {
    if (!r.ok) return 'الباسورد لازم يبقى: ${r.label}';
  }
  if (_common.contains(p.toLowerCase()) || p.split('').toSet().length <= 2) {
    return 'الباسورد ده شائع جدًا، اختار حاجة تانية';
  }
  if (username.length >= 3 && p.toLowerCase().contains(username.toLowerCase())) {
    return 'الباسورد مينفعش يحتوي على اسم المستخدم';
  }
  return null;
}

// ---- email ------------------------------------------------------------------

final _emailRe = RegExp(
    r"^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+$");

// null = the shape is fine. (Only the confirmation email proves it is real.)
String? emailError(String raw) {
  final e = raw.trim();
  if (e.isEmpty) return 'مطلوب';
  const bad = 'اكتب إيميل صحيح';
  if (e.length > 254 || !_emailRe.hasMatch(e)) return bad;
  final local = e.substring(0, e.indexOf('@'));
  if (local.startsWith('.') || local.endsWith('.') || local.contains('..')) {
    return bad;
  }
  final tld = e.substring(e.lastIndexOf('.') + 1);
  if (tld.length < 2 || RegExp(r'[0-9]').hasMatch(tld)) return bad;
  return null;
}

const _typos = {
  'gmial.com': 'gmail.com',
  'gmai.com': 'gmail.com',
  'gamil.com': 'gmail.com',
  'gnail.com': 'gmail.com',
  'gmail.con': 'gmail.com',
  'hotmial.com': 'hotmail.com',
  'hotmal.com': 'hotmail.com',
  'hotmail.con': 'hotmail.com',
  'yaho.com': 'yahoo.com',
  'yahooo.com': 'yahoo.com',
  'yahoo.con': 'yahoo.com',
  'outlok.com': 'outlook.com',
  'outlook.con': 'outlook.com',
};

// A fixed address when the domain looks like a typo of a common one, else null.
String? emailSuggestion(String raw) {
  final e = raw.trim().toLowerCase();
  final i = e.lastIndexOf('@');
  if (i < 1) return null;
  final fix = _typos[e.substring(i + 1)];
  return fix == null ? null : '${e.substring(0, i)}@$fix';
}

// The checklist shown under a new-password field while the person types.
class PasswordChecklist extends StatelessWidget {
  final String password;
  const PasswordChecklist(this.password, {super.key});

  @override
  Widget build(BuildContext context) {
    final good = Theme.of(context).brightness == Brightness.dark
        ? Colors.greenAccent.shade200
        : Colors.green.shade700;
    final idle = Theme.of(context).hintColor;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final r in passwordRules(password))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(r.ok ? Icons.check_circle : Icons.radio_button_unchecked,
                    size: 16, color: r.ok ? good : idle),
                const SizedBox(width: 6),
                Text(r.label,
                    style: TextStyle(
                        fontSize: 12, color: r.ok ? good : idle)),
              ]),
            ),
        ]),
      ),
    );
  }
}
