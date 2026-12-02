import 'package:supabase_flutter/supabase_flutter.dart';

/// تحويل أخطاء الخادم إلى رسائل عربية مفهومة للمستخدم.
///
/// دوال قاعدة البيانات ترفع رموزًا ثابتة مثل INVALID_COUPON (انظر 002_functions.sql)
/// وهذا الملف يترجمها. مرتبط بـ: كل الشاشات التي تعرض رسالة خطأ.
class ErrorMapper {
  ErrorMapper._();

  static const _codes = {
    'NOT_AUTHENTICATED': 'يجب تسجيل الدخول أولًا',
    'FORBIDDEN': 'ليست لديك صلاحية لهذه العملية',
    'ACCOUNT_SUSPENDED': 'تم إيقاف هذا الحساب، تواصل مع الإدارة',
    'REGISTRATION_CLOSED': 'التسجيل متوقف حاليًا من الإدارة',
    'GUEST_DISABLED': 'التصفح كضيف غير متاح حاليًا، أنشئ حسابًا',
    'FAMILY_UNAVAILABLE': 'هذا المتجر غير متاح حاليًا',
    'FAMILY_CLOSED': 'المتجر مغلق الآن ولا يستقبل طلبات',
    'EMPTY_CART': 'السلة فارغة',
    'ADDRESS_REQUIRED': 'أدخل عنوان التوصيل',
    'CONTACT_REQUIRED': 'أدخل الاسم ورقم الجوال',
    'PRODUCT_UNAVAILABLE': 'أحد المنتجات لم يعد متاحًا، حدّث السلة',
    'OUT_OF_STOCK': 'الكمية المطلوبة غير متوفرة',
    'INVALID_COUPON': 'الكوبون غير صالح أو لا يحقق الحد الأدنى للطلب',
    'OPEN_ORDERS_LIMIT': 'وصلت للحد الأقصى من الطلبات المفتوحة كضيف، وثّق حسابك',
    'INVALID_TRANSITION': 'لا يمكن تغيير الطلب إلى هذه الحالة الآن',
    'REASON_REQUIRED': 'اكتب سبب الرفض أو الإلغاء',
    'ORDER_NOT_COMPLETED': 'التقييم متاح بعد اكتمال الطلب فقط',
    'VERIFY_REQUIRED': 'وثّق حسابك أولًا لاستخدام هذه الميزة',
    'CHAT_DISABLED': 'المحادثات متوقفة حاليًا',
    'BLOCKED': 'هذه المحادثة محظورة',
    'CONVERSATION_CLOSED': 'هذه المحادثة مغلقة',
    'CANNOT_SUSPEND_SELF': 'لا يمكنك إيقاف حسابك',
    'ADMIN_CANNOT_DELETE': 'لا يمكن حذف حساب الأدمن من التطبيق',
  };

  static String message(Object error) {
    final raw = switch (error) {
      PostgrestException e => e.message,
      AuthException e => e.message,
      StorageException e => e.message,
      _ => error.toString(),
    };
    for (final entry in _codes.entries) {
      if (raw.contains(entry.key)) return entry.value;
    }
    if (raw.contains('Database error saving new user')) return 'التسجيل متوقف حاليًا أو البيانات غير صالحة';
    if (raw.contains('Invalid login credentials')) return 'البريد أو كلمة المرور غير صحيحة';
    if (raw.contains('Email not confirmed')) return 'أكّد بريدك الإلكتروني من الرسالة المرسلة';
    if (raw.contains('User already registered')) return 'هذا البريد مسجل مسبقًا';
    if (raw.contains('Password should be')) return 'كلمة المرور قصيرة (٦ أحرف على الأقل)';
    if (raw.contains('Token has expired') || raw.contains('invalid')) return 'الرمز غير صحيح أو منتهي';
    if (raw.contains('Anonymous sign-ins are disabled')) return 'فعّل Anonymous Sign-ins من لوحة Supabase';
    if (raw.contains('SocketException') || raw.contains('Failed host lookup')) return 'لا يوجد اتصال بالإنترنت';
    if (raw.contains('duplicate key')) return 'هذه البيانات موجودة مسبقًا';
    return 'حدث خطأ غير متوقع، حاول مرة أخرى';
  }
}
