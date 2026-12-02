/// إعدادات الاتصال بالخلفية وثوابت التطبيق العامة.
///
/// المفتاح هنا هو مفتاح anon العام (آمن للنشر داخل التطبيق)،
/// لأن الحماية الحقيقية مطبقة في قاعدة البيانات عبر سياسات RLS.
/// مرتبط بـ: main.dart (تهيئة Supabase).
class AppConfig {
  AppConfig._();

  static const String appName = 'حِرفة وبيت';

  /// رابط مشروع Supabase "حرفه"
  static const String supabaseUrl = 'https://xhkhehlakvrpqaacntax.supabase.co';

  /// مفتاح anon العام للمشروع
  static const String supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Inhoa2hlaGxha3ZycHFhYWNudGF4Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYxNjE0ODQsImV4cCI6MjExMTczNzQ4NH0.OjWAYEWId8oL8fLGOIzA-gk2CdU5AfZ20FXwlmtC7oA';

  /// رمز العملة المعروض بجانب الأسعار
  static const String currency = 'ر.ي';

  /// عدد العناصر في كل صفحة عند التحميل التدريجي (Pagination)
  static const int pageSize = 20;
}
