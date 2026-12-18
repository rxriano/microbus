# هيكل مجلد lib

كل فولدر له مسؤولية واحدة، وكل ملف فيه كلاس رئيسي (أو مجموعة صغيرة مرتبطة).

| الفولدر | مسؤوليته | أمثلة |
|---|---|---|
| `main.dart` | نقطة التشغيل فقط: Firebase وتحميل الـ stores و`runApp` | |
| `app.dart` | الجذر: الثيم واتجاه RTL و`RootGate` (يقرر أي شاشة تظهر) | |
| `data/` | الحالة والتخزين المحلي (من غير واجهة) | `app_store`, `trip_state`, `ledger`, `line` |
| `cloud/` | المزامنة مع Firestore | `cloud_sync` |
| `auth/` | الحسابات: المنطق والشاشات والقواعد | `auth_controller`, `auth_screen`, `validators` |
| `features/trip/` | شاشة الرحلة والدفع | `trip_screen`, `pay_sheet` |
| `features/finance/` | التقويم والحسابات | `calendar_screen`, `day_screen`, `expense_sheet` |
| `features/settings/` | الإعدادات والبروفايل وعن التطبيق | `settings_screen`, `profile_screen`, `line_editor` |
| `widgets/` | مكوّنات واجهة تُستخدم في أكتر من شاشة | `avatar_view`, `plate_view`, `avatar_cropper` |
| `utils/` | دوال مساعدة بلا واجهة | `digits` |
| `firebase_options.dart` | ملف مولّد من FlutterFire، ما تعدّلوش | |

## أين أضيف...؟
- **شاشة جديدة:** فولدر جديد جوه `features/` باسم الميزة.
- **حالة أو تخزين جديد:** ملف في `data/`.
- **شيء بيتزامن مع السحابة:** `cloud/cloud_sync.dart` + ما يلزم في `data/`.
- **ويدجت بتتكرر في شاشتين أو أكتر:** `widgets/`.

## قواعد
- الـ import بصيغة `package:microbus/...` دايمًا.
- الشاشات في `features/` تعتمد على `data/` و`auth/` و`widgets/`، ومفيش ملف في `data/` يعتمد على شاشة.
