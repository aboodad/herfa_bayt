import 'package:intl/intl.dart';

import '../config/app_config.dart';

/// تنسيق الأسعار والتواريخ للعرض بالعربية.
/// مرتبط بـ: بطاقات المنتجات، السلة، الطلبات، لوحات الإحصائيات.
class Fmt {
  Fmt._();

  static final _money = NumberFormat.decimalPattern('ar');

  /// 6000 ← "٦٬٠٠٠ ر.ي"
  static String price(num v) => '${_money.format(v.round())} ${AppConfig.currency}';

  /// رقم بفواصل الآلاف بدون عملة
  static String number(num v) => _money.format(v);

  static String date(DateTime d) => DateFormat('d MMMM yyyy', 'ar').format(d);
  static String dateTime(DateTime d) => DateFormat('d MMM، h:mm a', 'ar').format(d);
  static String time(DateTime d) => DateFormat('h:mm a', 'ar').format(d);
  static String dayShort(DateTime d) => DateFormat('E', 'ar').format(d);

  /// "منذ ٥ دقائق" بأسلوب بسيط
  static String ago(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'الآن';
    if (diff.inMinutes < 60) return 'منذ ${number(diff.inMinutes)} د';
    if (diff.inHours < 24) return 'منذ ${number(diff.inHours)} س';
    if (diff.inDays < 7) return 'منذ ${number(diff.inDays)} يوم';
    return date(d);
  }

  /// عداد تنازلي "٠٢:١٤:٠٥" لبطاقات العروض
  static String countdown(Duration d) {
    if (d.isNegative) return 'انتهى';
    String two(int n) => NumberFormat('00', 'ar').format(n);
    final days = d.inDays;
    final hms = '${two(d.inHours % 24)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
    return days > 0 ? '${number(days)} يوم  $hms' : hms;
  }

  /// توحيد رقم الجوال لاستخدامه في رابط واتساب (أرقام فقط بالصيغة الدولية)
  static String whatsappDigits(String phone) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    var p = phone.split('').map((c) => arabic.contains(c) ? arabic.indexOf(c).toString() : c).join();
    p = p.replaceAll(RegExp(r'[^0-9]'), '');
    if (p.startsWith('00')) p = p.substring(2);
    if (p.startsWith('7') && p.length == 9) p = '967$p'; // رقم يمني محلي
    return p;
  }
}
