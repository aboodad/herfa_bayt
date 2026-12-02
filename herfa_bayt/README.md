# حِرفة وبيت — تطبيق الأسر المنتجة

منصة متعددة الأدوار (عميل / أسرة منتجة / إدارة) مبنية بـ **Flutter** وقاعدة بيانات **Supabase**،
وإشعارات **Firebase Cloud Messaging**، وإتمام الطلب والدفع عبر **واتساب**.

> الشرح الكامل للكود والعمليات والواجهات وقاعدة البيانات موجود في:
> **[`docs/شرح_المشروع.md`](docs/شرح_المشروع.md)** — اقرأه كاملًا قبل المناقشة.
> فلسفة التصميم والهوية البصرية: **[`docs/DESIGN.md`](docs/DESIGN.md)**

---

## التشغيل على Android Studio خطوة بخطوة

### 1) المتطلبات (مرة واحدة)
| الأداة | الإصدار | ملاحظات |
|---|---|---|
| Flutter SDK | 3.29 أو أحدث | من flutter.dev — تأكد بالأمر `flutter --version` |
| Android Studio | أي إصدار حديث | مع إضافتي **Flutter** و **Dart** من: Settings ← Plugins |
| Android SDK | API 34 أو أحدث | من: Settings ← Android SDK |
| جهاز | محاكي Android أو جوال حقيقي | فعّل "خيارات المطور" و USB Debugging في الجوال |

نفّذ في الطرفية: `flutter doctor` وتأكد أن كل البنود عليها ✓ (خصوصًا Android toolchain).

### 2) فتح المشروع
1. فك ضغط المجلد `herfa_bayt` في مسار **بدون مسافات أو حروف عربية** (مثل `C:\projects\herfa_bayt`).
2. Android Studio ← **Open** ← اختر مجلد `herfa_bayt`.

### 3) توليد مجلد Android (مرة واحدة)
افتح **Terminal** داخل Android Studio (أسفل الشاشة) ونفّذ بالترتيب:

```bash
flutter create --org com.herfabayt --platforms android .
dart run tool/setup_android.dart
flutter pub get
```

- الأمر الأول يُنشئ مجلد `android/` (لا يلمس مجلد `lib/` ولا يغيّر الكود).
- الأمر الثاني يضيف صلاحية الإنترنت، وصلاحية فتح واتساب، ويضبط `minSdk = 23`.
- الأمر الثالث يحمّل المكتبات.

### 4) التشغيل
اختر الجهاز من القائمة العلوية ثم اضغط ▶ **Run** (أو `flutter run`).

### 5) الحسابات التجريبية (جاهزة في قاعدة البيانات)
كلمة المرور لكل الحسابات: **`Herfa@2026`**

| الدور | البريد | ماذا ستجد |
|---|---|---|
| الأدمن | `admin@herfa.app` | لوحة الإحصائيات، منتج ينتظر المراجعة، أسرة تنتظر الاعتماد، تذكرة دعم |
| أسرة معتمدة | `umsalem@herfa.app` | مطبخ أم سالم: طلب مكتمل ومدفوع، تقييم ٥ نجوم |
| أسرة معتمدة | `darbakhoor@herfa.app` | دار البخور: طلب جديد بكوبون، محادثة مع عميلة، تذكرة دعم |
| أسرة قيد المراجعة | `newfamily@herfa.app` | شاشة "متجرك قيد المراجعة" |
| عميل | `customer@herfa.app` | طلبان، محادثة، إعلانات وعروض في الرئيسية |
| كوبون | `HERFA10` | خصم ١٠٪ لطلب ٣٬٠٠٠ ر.ي فأكثر |

---

## إعدادات لوحة Supabase (مرة واحدة)

المشروع **حرفه** على Supabase جاهز بالجداول والدوال والبيانات. افتح [supabase.com/dashboard](https://supabase.com/dashboard) ← مشروع حرفه:

1. **Authentication ← Sign In / Providers ← Anonymous Sign-Ins: فعّله**
   مطلوب لزر "تصفح كضيف" ولطريقة الدخول "بدون مصادقة".
2. **Authentication ← Sign In / Providers ← Email ← Confirm email**
   أثناء التجربة والمناقشة: **أوقفه** ليدخل المستخدم الجديد فورًا. (في الإطلاق الحقيقي: فعّله.)
3. (اختياري) **Phone**: لطريقة الدخول برمز OTP تحتاج مزود SMS مثل Twilio. بدونه استخدم البريد.
4. (اختياري) **Authentication ← Attack Protection ← Leaked password protection**: فعّله.

## الإشعارات الفورية Firebase (اختياري — التطبيق يعمل بدونها)
بدون Firebase تظهر الإشعارات داخل التطبيق (شاشة الجرس) فقط. لتفعيل Push على الجوال:
1. أنشئ مشروعًا في [console.firebase.google.com](https://console.firebase.google.com) ← أضف تطبيق Android
   باسم الحزمة `com.herfabayt.herfa_bayt`.
2. نزّل `google-services.json` وضعه في `android/app/`، ثم أعد تشغيل: `dart run tool/setup_android.dart`.
3. Firebase ← Project settings ← Service accounts ← **Generate new private key** (ملف JSON).
4. Supabase ← Edge Functions ← Secrets ← أضف سرًا باسم `FIREBASE_SERVICE_ACCOUNT` وألصق محتوى الملف كاملًا.

---

## مشاكل شائعة
| المشكلة | الحل |
|---|---|
| `Anonymous sign-ins are disabled` | الخطوة 1 في إعدادات Supabase |
| تسجيل حساب جديد ولا يدخل | أوقف Confirm email (الخطوة 2) أو أكّد البريد من الرسالة |
| `minSdkVersion 21 cannot be smaller than 23` | نفّذ `dart run tool/setup_android.dart` |
| تعارض إصدارات عند `pub get` | `flutter pub upgrade --major-versions` |
| زر واتساب لا يفتح | ثبّت واتساب على المحاكي/الجوال، وتأكد من تنفيذ سكربت الإعداد |
| الخطوط تظهر بالخط الافتراضي | الخطوط تُحمّل من الإنترنت أول مرة (google_fonts) — تأكد من الاتصال |

## هيكل المجلدات باختصار
```
herfa_bayt/
├── lib/                    كود التطبيق (Flutter)
│   ├── main.dart           نقطة البداية
│   ├── app.dart            الثيم واللغة العربية والموجّه
│   ├── core/               الإعدادات، الثيم، الخدمات، العناصر المشتركة، رسوم 3D
│   ├── data/               النماذج (models) والمستودعات (repositories) للتعامل مع Supabase
│   ├── state/              حالة التطبيق: الجلسة، السلة، المفضلة، الثيم
│   └── features/           الشاشات مقسمة حسب الدور: customer / family / admin / shared / auth
├── supabase/
│   ├── migrations/         ملفات SQL لقاعدة البيانات بالترتيب (001 ← 009)
│   └── functions/          Edge Function لإرسال إشعارات FCM
├── tool/setup_android.dart سكربت تجهيز Android
└── docs/                   الشرح الكامل + فلسفة التصميم
```
