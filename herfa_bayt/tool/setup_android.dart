// =====================================================================
// حِرفة وبيت | سكربت تجهيز مجلد Android بعد تنفيذ: flutter create .
//
// التشغيل (من جذر المشروع):
//    dart run tool/setup_android.dart
//
// ماذا يفعل؟
//  1) يضيف صلاحية الإنترنت إلى AndroidManifest.xml (ضرورية لنسخة Release)
//  2) يضيف <queries> حتى يستطيع التطبيق فتح واتساب والروابط على Android 11+
//  3) يغير اسم التطبيق الظاهر إلى "حِرفة وبيت"
//  4) يرفع minSdk إلى 23 (مطلوب لمكتبات Firebase)
//  5) إذا وجد android/app/google-services.json يفعّل إضافة Google Services للإشعارات
// السكربت آمن للتشغيل أكثر من مرة (لا يكرر الإضافات).
// =====================================================================
import 'dart:io';

void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml');
  if (!manifest.existsSync()) {
    stderr.writeln('لم يُعثر على مجلد android. نفّذ أولًا:  flutter create --org com.herfabayt --platforms android .');
    exit(1);
  }

  // ---------- 1-3: AndroidManifest.xml ----------
  var m = manifest.readAsStringSync();
  if (!m.contains('android.permission.INTERNET')) {
    m = m.replaceFirst(RegExp(r'<application'), '<uses-permission android:name="android.permission.INTERNET"/>\n    <application');
  }
  if (!m.contains('com.whatsapp')) {
    const queries = '''
    <queries>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="https" />
        </intent>
        <package android:name="com.whatsapp" />
        <package android:name="com.whatsapp.w4b" />
    </queries>
''';
    if (m.contains('<queries>')) {
      m = m.replaceFirst('<queries>', '<queries>\n        <package android:name="com.whatsapp" />\n        <package android:name="com.whatsapp.w4b" />\n        <intent><action android:name="android.intent.action.VIEW" /><data android:scheme="https" /></intent>');
    } else {
      m = m.replaceFirst('</manifest>', '$queries</manifest>');
    }
  }
  m = m.replaceFirst(RegExp(r'android:label="[^"]*"'), 'android:label="حِرفة وبيت"');
  manifest.writeAsStringSync(m);
  stdout.writeln('✓ AndroidManifest.xml');

  // ---------- 4-5: ملفات Gradle (تدعم Kotlin DSL .kts و Groovy) ----------
  final appGradle = [File('android/app/build.gradle.kts'), File('android/app/build.gradle')].firstWhere((f) => f.existsSync());
  final isKts = appGradle.path.endsWith('.kts');
  var g = appGradle.readAsStringSync();
  g = g.replaceAll(RegExp(r'minSdk(Version)?\s*=?\s*flutter\.minSdkVersion'), isKts ? 'minSdk = 23' : 'minSdkVersion 23');

  final hasGoogleJson = File('android/app/google-services.json').existsSync();
  if (hasGoogleJson && !g.contains('com.google.gms.google-services')) {
    g = g.replaceFirst(
      RegExp(r'plugins\s*\{'),
      isKts ? 'plugins {\n    id("com.google.gms.google-services")' : "plugins {\n    id 'com.google.gms.google-services'",
    );
  }
  appGradle.writeAsStringSync(g);
  stdout.writeln('✓ ${appGradle.path} (minSdk 23)');

  if (hasGoogleJson) {
    final settings = [File('android/settings.gradle.kts'), File('android/settings.gradle')].firstWhere((f) => f.existsSync());
    var s = settings.readAsStringSync();
    if (!s.contains('com.google.gms.google-services')) {
      final line = settings.path.endsWith('.kts')
          ? '    id("com.google.gms.google-services") version "4.4.2" apply false'
          : '    id "com.google.gms.google-services" version "4.4.2" apply false';
      // إضافة السطر مباشرة بعد بداية كتلة plugins {
      s = s.replaceFirstMapped(RegExp(r'plugins\s*\{'), (mm) => '${mm[0]}\n$line');
      settings.writeAsStringSync(s);
    }
    stdout.writeln('✓ Firebase (google-services) مفعّل');
  } else {
    stdout.writeln('ℹ لم يُعثر على google-services.json — التطبيق يعمل، والإشعارات تظهر داخله فقط حتى تضيف ملف Firebase.');
  }
  stdout.writeln('\nتم. شغّل الآن:  flutter pub get  ثم  flutter run');
}
