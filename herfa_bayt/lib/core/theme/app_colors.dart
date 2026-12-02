import 'package:flutter/material.dart';

/// لوحة ألوان هوية "حِرفة وبيت".
///
/// مستوحاة من مواد البيت والحرفة: طين الفخار (تيراكوتا)، البن المحمّص (إسبريسو)،
/// ورق الكرافت (كريمي)، الزعفران، وصبغة النيلة. لا تدرجات بنفسجية ولا ألوان نيون.
/// مرتبط بـ: app_theme.dart وكل الواجهات.
class AppColors {
  AppColors._();

  // الأساسية
  static const terracotta = Color(0xFFC85028);
  static const terracottaDeep = Color(0xFFA8401C); // للنصوص الصغيرة (تباين 5.7:1)
  static const terracottaSoft = Color(0xFFF6E3D9);
  static const espresso = Color(0xFF2B1D17);
  static const cream = Color(0xFFFAF6F1);
  static const surface = Color(0xFFFFFDFB);
  static const sand = Color(0xFFEADFD3);
  static const inkMuted = Color(0xFF7D6B61);

  // الثانوية
  static const saffron = Color(0xFFD9A441);
  static const sage = Color(0xFF7A8B6F);
  static const clay = Color(0xFF8C5A3C);
  static const indigo = Color(0xFF2F6F6A);

  // الحالات
  static const success = Color(0xFF1F8A4C);
  static const warning = Color(0xFFE0A100);
  static const error = Color(0xFFC62828);
  static const info = Color(0xFF2F6FB0);
  static const whatsapp = Color(0xFF25D366);

  // الوضع الليلي
  static const nightBg = Color(0xFF1A1310);
  static const nightSurface = Color(0xFF251B16);
  static const nightLine = Color(0xFF3A2C25);
  static const nightText = Color(0xFFF3EAE2);
  static const terracottaNight = Color(0xFFE0703F);

  /// تحويل لون من نص Hex (مثل "#C85028") القادم من جدول categories
  static Color fromHex(String? hex, {Color fallback = terracotta}) {
    if (hex == null || hex.isEmpty) return fallback;
    final clean = hex.replaceAll('#', '');
    final value = int.tryParse(clean.length == 6 ? 'FF$clean' : clean, radix: 16);
    return value == null ? fallback : Color(value);
  }

  /// تحويل لون إلى نص Hex للحفظ في قاعدة البيانات
  static String toHex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
}
