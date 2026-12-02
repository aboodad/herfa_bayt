import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// العناصر الزخرفية لهوية "حِرفة وبيت": شريط السدو، الشعار، وأيقونات التصنيفات.
/// كلها مرسومة بالكود (CustomPainter) لتكون حادة على أي مقاس وبدون ملفات صور.

/// شريط نقش مستوحى من السدو والنسيج اليدوي: مثلثات ومعينات متكررة بخطوط رفيعة.
/// مرتبط بـ: ترويسة الرئيسية، شاشات الدخول، أعلى لوحات التحكم.
class SaduBand extends StatelessWidget {
  const SaduBand({super.key, this.height = 18, this.color, this.accent, this.opacity = 1});
  final double height;
  final Color? color;
  final Color? accent;
  final double opacity;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _SaduPainter(
            (color ?? AppColors.terracotta).withValues(alpha: opacity),
            (accent ?? AppColors.saffron).withValues(alpha: opacity),
          ),
        ),
      );
}

class _SaduPainter extends CustomPainter {
  _SaduPainter(this.color, this.accent);
  final Color color;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final unit = h * 1.6;
    final line = Paint()
      ..color = color
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;
    final fill = Paint()..color = color;
    final dot = Paint()..color = accent;

    canvas.drawLine(Offset(0, 0.5), Offset(size.width, 0.5), line);
    canvas.drawLine(Offset(0, h - 0.5), Offset(size.width, h - 0.5), line);

    var i = 0;
    for (var x = 0.0; x < size.width + unit; x += unit, i++) {
      // مثلثات متقابلة (أسنان النسيج)
      final tri = Path()
        ..moveTo(x, h * .22)
        ..lineTo(x + unit / 2, h * .5)
        ..lineTo(x, h * .78)
        ..close();
      canvas.drawPath(tri, i.isEven ? fill : line);
      // معين صغير في المنتصف
      final cxm = x + unit * .75;
      final d = Path()
        ..moveTo(cxm, h * .32)
        ..lineTo(cxm + h * .18, h * .5)
        ..lineTo(cxm, h * .68)
        ..lineTo(cxm - h * .18, h * .5)
        ..close();
      canvas.drawPath(d, i % 3 == 0 ? dot : line);
    }
  }

  @override
  bool shouldRepaint(covariant _SaduPainter old) => old.color != color;
}

/// خلفية خفيفة جدًا من نقش معينات (لشاشات الترحيب وترويسات الصفحات)
class LatticeBackground extends StatelessWidget {
  const LatticeBackground({super.key, this.color, this.spacing = 34});
  final Color? color;
  final double spacing;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _LatticePainter((color ?? (context.isDark ? AppColors.nightLine : AppColors.sand)).withValues(alpha: .7), spacing),
        size: Size.infinite,
      );
}

class _LatticePainter extends CustomPainter {
  _LatticePainter(this.color, this.spacing);
  final Color color;
  final double spacing;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = .8;
    for (var x = -size.height; x < size.width + size.height; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x + size.height, size.height), p);
      canvas.drawLine(Offset(x + size.height, 0), Offset(x, size.height), p);
    }
  }

  @override
  bool shouldRepaint(covariant _LatticePainter old) => old.color != color;
}

/// شعار التطبيق: رمز المبخرة + اسم "حِرفة وبيت"
class HerfaLogo extends StatelessWidget {
  const HerfaLogo({super.key, this.size = 28, this.showText = true, this.color});
  final double size;
  final bool showText;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.colors.onSurface;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        VesselGlyph(size: size, color: AppColors.terracotta),
        if (showText) ...[
          SizedBox(width: size * .3),
          Text('حِرفة وبيت', style: context.text.titleLarge?.copyWith(fontSize: size * .78, color: c, letterSpacing: -.3)),
        ],
      ],
    );
  }
}

/// رمز إناء/مبخرة مبسط بخط واحد (يُستخدم في الشعار وأيقونة تصنيف الفخار)
class VesselGlyph extends StatelessWidget {
  const VesselGlyph({super.key, this.size = 24, this.color = AppColors.terracotta, this.filled = true});
  final double size;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _VesselPainter(color, filled));
}

class _VesselPainter extends CustomPainter {
  _VesselPainter(this.color, this.filled);
  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final body = Path()
      ..moveTo(w * .36, h * .14)
      ..lineTo(w * .64, h * .14)
      ..lineTo(w * .60, h * .26)
      ..cubicTo(w * .92, h * .36, w * .94, h * .70, w * .66, h * .80)
      ..lineTo(w * .72, h * .92)
      ..lineTo(w * .28, h * .92)
      ..lineTo(w * .34, h * .80)
      ..cubicTo(w * .06, h * .70, w * .08, h * .36, w * .40, h * .26)
      ..close();
    final paint = Paint()
      ..color = color
      ..style = filled ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeWidth = w * .075
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(body, paint);
    // خط النقش على البطن
    final band = Paint()
      ..color = filled ? AppColors.saffron : color
      ..strokeWidth = w * .06
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(w * .22, h * .53), Offset(w * .78, h * .53), band);
  }

  @override
  bool shouldRepaint(covariant _VesselPainter old) => old.color != color;
}

/// أيقونة التصنيف حسب المفتاح المخزن في جدول categories.icon
/// مرتبط بـ: شريط التصنيفات في الرئيسية، شاشة إدارة التصنيفات.
class CategoryGlyph extends StatelessWidget {
  const CategoryGlyph({super.key, required this.iconKey, required this.color, this.size = 26});
  final String iconKey;
  final Color color;
  final double size;

  /// المفاتيح المتاحة للأدمن عند إضافة تصنيف
  static const options = <String, String>{
    'food': 'مأكولات',
    'sweets': 'حلويات',
    'pottery': 'فخار',
    'perfume': 'عطور وبخور',
    'embroidery': 'تطريز',
    'gift': 'هدايا',
    'home': 'ديكور منزلي',
    'jewelry': 'إكسسوارات',
    'category': 'عام',
  };

  static IconData iconFor(String key) => switch (key) {
        'food' => Icons.soup_kitchen_outlined,
        'sweets' => Icons.cake_outlined,
        'perfume' => Icons.spa_outlined,
        'embroidery' => Icons.checkroom_outlined,
        'gift' => Icons.card_giftcard_outlined,
        'home' => Icons.chair_outlined,
        'jewelry' => Icons.diamond_outlined,
        _ => Icons.category_outlined,
      };

  @override
  Widget build(BuildContext context) =>
      iconKey == 'pottery' ? VesselGlyph(size: size, color: color, filled: false) : Icon(iconFor(iconKey), color: color, size: size);
}

/// نجمة ثمانية (نجمة إسلامية) صغيرة تُستخدم كفاصل أو علامة
class OctaStar extends StatelessWidget {
  const OctaStar({super.key, this.size = 10, this.color = AppColors.saffron});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Transform.rotate(
        angle: math.pi / 8,
        child: Stack(alignment: Alignment.center, children: [
          Container(width: size * .72, height: size * .72, color: color),
          Transform.rotate(angle: math.pi / 4, child: Container(width: size * .72, height: size * .72, color: color)),
        ]),
      );
}
