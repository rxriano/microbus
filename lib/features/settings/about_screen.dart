// About page and privacy policy.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// ---- fill these in before publishing -----------------------------------------
const kAppName = 'microbus';
const kAppVersion = '1.0.0'; // keep in step with `version:` in pubspec.yaml
const kDeveloper = 'RIANO';
const kContactEmail = 'yoyanjo@gmail.com';
// Where the web pages in the `site` folder are published (Firebase Hosting).
const kSiteUrl = 'https://microbus-c7ebb.web.app';
const kPrivacyUrl = '$kSiteUrl/privacy.html';
const kDeleteUrl = '$kSiteUrl/delete-account.html';

void _copy(BuildContext context, String text, String msg) {
  Clipboard.setData(ClipboardData(text: text));
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('عن التطبيق')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Center(
          child: CircleAvatar(
            radius: 40,
            backgroundColor: cs.primaryContainer,
            child: Icon(Icons.airport_shuttle,
                size: 40, color: cs.onPrimaryContainer),
          ),
        ),
        const SizedBox(height: 12),
        const Center(
          child: Text(kAppName,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        ),
        const Center(child: Text('النسخة $kAppVersion')),
        const SizedBox(height: 16),
        const Text(
          'حاسبة أجرة ذكية لسائق الميكروباص: تسجّل ركاب كل رحلة ومن دفع ومن له باقي، وتحسب دخلك ومصروفاتك اليومية والشهرية.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        const Divider(),
        const ListTile(
          leading: Icon(Icons.person_outline),
          title: Text('المطوّر'),
          subtitle: Text(kDeveloper),
        ),
        ListTile(
          leading: const Icon(Icons.email_outlined),
          title: const Text('للتواصل'),
          subtitle:
              const Text(kContactEmail, textDirection: TextDirection.ltr),
          trailing: const Icon(Icons.copy, size: 18),
          onTap: () => _copy(context, kContactEmail, 'اتنسخ الإيميل'),
        ),
        ListTile(
          leading: const Icon(Icons.privacy_tip_outlined),
          title: const Text('سياسة الخصوصية'),
          trailing: const Icon(Icons.chevron_left),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const PrivacyScreen())),
        ),
        ListTile(
          leading: const Icon(Icons.description_outlined),
          title: const Text('التراخيص'),
          trailing: const Icon(Icons.chevron_left),
          onTap: () => showLicensePage(
              context: context,
              applicationName: kAppName,
              applicationVersion: kAppVersion),
        ),
      ]),
    );
  }
}

// The same text as site/privacy.html (Arabic part).
const _policy = <(String, String)>[
  ('مقدمة', 'microbus تطبيق لسائقي الميكروباص: يحسب الأجرة، ويسجّل ركاب كل رحلة ومن دفع ومن له باقي، ويحسب دخلك ومصروفاتك اليومية والشهرية. توضّح هذه الصفحة البيانات التي يحفظها التطبيق وكيف تُستخدم.'),
  ('البيانات التي نحفظها', '• بيانات الحساب: الاسم الأول والأخير، البريد الإلكتروني، اسم المستخدم، نوع الحساب (سائق أو زبون)، ورقم الهاتف (اختياري). كلمة المرور تُدار بواسطة Firebase Authentication ولا نستطيع الاطلاع عليها.\n• الملف الشخصي: صورة الحساب (بعد القص)، حروف وأرقام لوحة السيارة، ورقم هاتف احتياطي (اختياري).\n• إعدادات التشغيل: الخطوط والمحطات وأسعار الأجرة التي تدخلها.\n• السجل المالي: الرحلات المنتهية (التاريخ، عدد الركاب، المبالغ المدفوعة)، والدخل اليدوي والمصروفات (بنزين، صيانة، أخرى) والملاحظات التي تكتبها عليها.\n• الرحلة الجارية (حالة الكراسي) تبقى على جهازك فقط ولا تُرفع.'),
  ('وضع الضيف', 'يمكنك استخدام التطبيق كضيف بدون حساب، وعندها تبقى كل بياناتك على جهازك فقط. عند إنشاء حساب أو تسجيل الدخول يمكنك نقل بيانات الضيف إلى حسابك.'),
  ('أين تُخزَّن البيانات', 'تُخزَّن البيانات على جهازك، وللحسابات المسجّلة تُخزَّن أيضًا في خدمات Google Firebase (Authentication وCloud Firestore) لمزامنتها بين أجهزتك. تعالج Google هذه البيانات بصفتها مزوّد خدمة وفق سياساتها. الاتصال بالخدمة مشفّر، وقواعد الحماية تمنع أي حساب من قراءة بيانات حساب آخر.'),
  ('كيف نستخدم البيانات', 'نستخدم بياناتك لتشغيل التطبيق فقط: تسجيل الدخول، ومزامنة بياناتك بين أجهزتك، وحساب إجماليات اليوم والشهر، وإرسال رسالة تأكيد البريد ورسالة استعادة كلمة المرور عند طلبك. لا نبيع بياناتك ولا نشاركها مع جهات إعلانية، ولا يحتوي التطبيق على إعلانات.\nلتمكين تسجيل الدخول باسم المستخدم، يُربط اسم المستخدم بالبريد الإلكتروني في سجل يستعلم عنه التطبيق قبل تسجيل الدخول.\nالتطبيق حاليًا لا يجمع موقعك الجغرافي.'),
  ('الاحتفاظ بالبيانات وحذفها', 'نحتفظ ببياناتك ما دام حسابك موجودًا. يمكنك حذف حسابك وكل بياناتك من داخل التطبيق: الإعدادات ← بروفايل السواق ← حذف الحساب وكل بياناتي. يُحذف الحساب واسم المستخدم والبيانات الشخصية والصورة والإعدادات والسجل المالي، من السحابة ومن الجهاز.\nإن لم يعد التطبيق على جهازك فيمكنك طلب الحذف من صفحة طلب حذف الحساب أو بمراسلتنا. قد تبقى نسخ احتياطية مؤقتة في أنظمة Google لفترة محدودة وفق سياساتها.'),
  ('الأطفال', 'التطبيق غير موجّه للأطفال دون 13 عامًا، ولا نجمع بياناتهم عن قصد.'),
  ('تغييرات هذه السياسة', 'قد نحدّث هذه السياسة، وسيتغيّر تاريخ آخر تحديث أعلاه عند ذلك.'),
  ('للتواصل', 'للتواصل أو لأي سؤال عن بياناتك: $kDeveloper — $kContactEmail'),
];

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('سياسة الخصوصية')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('آخر تحديث: ديسمبر 2026'),
        const SizedBox(height: 8),
        for (final (title, body) in _policy) ...[
          const SizedBox(height: 12),
          Text(title, style: t.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(body, style: const TextStyle(height: 1.6)),
        ],
        const SizedBox(height: 20),
        const Divider(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.link),
          title: const Text('نسخة الويب من السياسة'),
          subtitle: const Text(kPrivacyUrl, textDirection: TextDirection.ltr),
          onTap: () => _copy(context, kPrivacyUrl, 'اتنسخ الرابط'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.delete_outline),
          title: const Text('طلب حذف الحساب (ويب)'),
          subtitle: const Text(kDeleteUrl, textDirection: TextDirection.ltr),
          onTap: () => _copy(context, kDeleteUrl, 'اتنسخ الرابط'),
        ),
      ]),
    );
  }
}
