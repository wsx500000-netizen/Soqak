# سوقك

سوقك تطبيق إعلانات وسوق عربي مبني بـ Flutter، بواجهة RTL وهوية موحدة على Android وiOS. يتيح استعراض الإعلانات، إنشاء إعلان للمراجعة، إنشاء الطلبات، وإدارة الإعلانات والمستخدمين والطلبات للمشرفين.

## تثبيت APK من GitHub

1. افتح صفحة **Releases** في مستودع GitHub.
2. نزّل ملف `soqak.apk`.
3. على هاتف Android فعّل **السماح بالتثبيت من هذا المصدر** عند طلب النظام.
4. افتح الملف وتابع التثبيت.

لإنتاج نسخة جديدة يتم إنشاء وسم Git وإرفاقه إلى GitHub:

```bash
git tag v1.0.1
git push origin v1.0.1
```

يبدأ GitHub Actions تلقائياً بناء APK ورفعـه كـ Artifact وإضافته إلى Release باسم الوسم.

يمكن أيضاً فتح **Actions → Build Android APK → Run workflow** لبناء نسخة يدوية، دون إنشاء Release.

### إعداد أسرار GitHub

في المستودع افتح:

**Settings → Secrets and variables → Actions → New repository secret**

أسرار Supabase الاختيارية المطلوبة للنسخة السحابية:

| الاسم | القيمة |
|---|---|
| `SUPABASE_URL` | عنوان مشروعك، مثل `https://xxxx.supabase.co` |
| `SUPABASE_ANON_KEY` | مفتاح publishable/anon فقط |

أسرار توقيع Android اختيارية لكنها موصى بها لأن فقدان الملف أو تغيره يمنع تحديث النسخة المثبتة:

| الاسم | القيمة |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | ملف JKS مشفر Base64 |
| `ANDROID_STORE_PASSWORD` | كلمة مرور متجر المفاتيح |
| `ANDROID_KEY_PASSWORD` | كلمة مرور المفتاح |
| `ANDROID_KEY_ALIAS` | اسم مفتاح التوقيع |

إذا لم تضف أسرار التوقيع، يولّد GitHub Actions مفتاحاً مؤقتاً لكل بناء. النسخة تعمل للتثبيت، لكن قد لا تقبل Android تحديثها باستخدام ملف توقيع مختلف.

لتوليد مفتاح دائم على جهازك من سطح أوامر Linux/macOS:

```bash
keytool -genkeypair -v \
  -keystore soqak-release.jks \
  -storepass 'كلمة_مرور_آمنة' \
  -keypass 'كلمة_مرور_آمنة' \
  -alias soqak \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -dname "CN=Soqak,O=Soqak,C=SA"
base64 -w 0 soqak-release.jks
```

انسخ ناتج الأمر الأخير بالكامل إلى Secret باسم `ANDROID_KEYSTORE_BASE64`. احتفظ بالملف الأصلي `soqak-release.jks` خارج Git ولا تشاركه.

## تشغيل محلي

يتطلب Flutter. لتشغيل النسخة المحلية دون خادم:

```bash
flutter pub get
flutter run
```

تُحفظ بيانات النسخة المحلية في SQLite على الجهاز. إنشاء حساب المشرف المحلي للتجربة فقط، وليس وسيلة صلاحيات آمنة لتطبيق منشور.

عند التشغيل المحلي، يُنشأ حساب المشرف التجريبي تلقائياً عند أول تشغيل:

| العنصر | القيمة |
|---|---|
| كلمة مرور المشرف المحلية | `SoqakDemo!2026` |

افتح **الملف الشخصي ← لوحة المشرف**، ثم أدخل كلمة المرور أعلاه. لا تستخدم كلمة المرور التجريبية مع بيانات حقيقية أو نسخة منشورة؛ حساب المشرف السحابي هو حساب Supabase مستقل ويمنح له الدور من SQL Editor.

## ربط Supabase

1. أنشئ مشروع Supabase.
2. نفّذ [supabase/schema.sql](./supabase/schema.sql) في SQL Editor للمشروع.
3. أضف عنوان المشروع ومفتاح **publishable/anon** إلى إعدادات التشغيل محلياً:

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLISHABLE_KEY
```

لا تضع `service_role` key أو كلمات المرور في التطبيق أو Git؛ مفتاح العميل وحده لا يمنح صلاحية المشرف، إذ تُفرض الصلاحيات بسياسات RLS ودور الحساب في قاعدة البيانات.

بعد إنشاء حسابك من التطبيق، امنحه دور الإدارة من SQL Editor، مع استبدال البريد بعنوان حسابك:

```sql
update public.profiles set role = 'admin' where email = 'owner@example.com';
```

لمنح صلاحية الإشراف بدلاً من الإدارة استخدم `supervisor`. يمكن للمشرفين والإداريين مراجعة الإعلانات وتغيير حالة المستخدمين والطلبات.

يدعم الربط السحابي حالياً المصادقة، الإعلانات وصورها، الطلبات، ولوحة إدارة الأدوار. تبقى المحادثات والمفضلة والسلة محلية؛ لا يوجد تحصيل إلكتروني أو مزامنة لهذه البيانات. الطلب المحفوظ ليس عملية دفع. أضف سياسة خصوصية نهائية وإعدادات البريد والدعم قبل إطلاق التطبيق.

## الشعار

ملفات الهوية في [assets/logo/](./assets/logo) وأيقونات التطبيق لمنصتي Android وiOS.
