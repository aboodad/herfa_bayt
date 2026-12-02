import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// مبخرة فخارية ثلاثية الأبعاد تدور ببطء، مرسومة بالكامل بالكود (بدون صور أو مكتبات 3D).
///
/// الفكرة (Lathe / خراطة): نأخذ "مقطعًا جانبيًا" للمبخرة (نصف قطر لكل ارتفاع)
/// وندوّره حول المحور الرأسي لنحصل على سطح، ثم:
///   1) نقسم السطح لمربعات صغيرة (حلقات × شرائح)
///   2) نحسب لكل مربع موقعه ثلاثي الأبعاد ونسقطه على الشاشة بمنظور (Perspective)
///   3) نخفي الأوجه الخلفية ونرتب الباقي من الأبعد للأقرب (Painter's algorithm)
///   4) نلون كل وجه حسب زاوية الضوء (Lambert shading) مع نقش محفور على البطن
/// ويتصاعد منها دخان بخور خفيف متحرك.
/// مرتبط بـ: شاشة البداية (Splash)، شاشات الترحيب، شاشة انتظار الاعتماد.
class Pottery3D extends StatefulWidget {
  const Pottery3D({super.key, this.size = 220, this.smoke = true, this.color = AppColors.terracotta});

  final double size;
  final bool smoke;
  final Color color;

  @override
  State<Pottery3D> createState() => _Pottery3DState();
}

class _Pottery3DState extends State<Pottery3D> with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size * 1.25,
        child: AnimatedBuilder(
          animation: _spin,
          builder: (_, __) => CustomPaint(
            painter: _LathePainter(angle: _spin.value * 2 * math.pi, smoke: widget.smoke, base: widget.color),
          ),
        ),
      ),
    );
  }
}

/// وجه صغير من السطح جاهز للرسم
class _Face {
  _Face(this.path, this.depth, this.color);
  final Path path;
  final double depth;
  final Color color;
}

class _LathePainter extends CustomPainter {
  _LathePainter({required this.angle, required this.smoke, required this.base});

  final double angle;
  final bool smoke;
  final Color base;

  static const _rings = 34;
  static const _slices = 44;
  static const _elevation = 0.38; // ميل الكاميرا للأسفل (راديان)

  /// المقطع الجانبي: (الارتفاع من 0 للأسفل إلى 1 للأعلى، نصف القطر)
  static const _profile = <List<double>>[
    [0.00, 0.40], [0.07, 0.42], [0.12, 0.30], [0.22, 0.26], [0.36, 0.48],
    [0.52, 0.62], [0.66, 0.56], [0.78, 0.40], [0.86, 0.30], [0.93, 0.33], [1.00, 0.40],
  ];

  /// نصف القطر عند ارتفاع t بتنعيم جيبي بين النقاط
  double _radius(double t) {
    for (var i = 0; i < _profile.length - 1; i++) {
      final a = _profile[i], b = _profile[i + 1];
      if (t <= b[0]) {
        final k = (t - a[0]) / (b[0] - a[0]);
        final s = (1 - math.cos(k * math.pi)) / 2;
        return a[1] + (b[1] - a[1]) * s;
      }
    }
    return _profile.last[1];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = w * 0.95; // ارتفاع الجسم
    final cx = size.width / 2;
    final cy = size.height * 0.60;
    final cosE = math.cos(_elevation), sinE = math.sin(_elevation);
    const focal = 3.2;

    // تحويل نقطة 3D إلى إحداثيات الشاشة + العمق
    (Offset, double) project(double x, double y, double z) {
      final y2 = y * cosE - z * sinE;
      final z2 = y * sinE + z * cosE;
      final s = focal / (focal - z2);
      return (Offset(cx + x * s * w * 0.5, cy - y2 * s * w * 0.5), z2);
    }

    // ظل أرضي ناعم
    final shadowCenter = project(0, -0.5 * h / (w * 0.5), 0).$1;
    canvas.drawOval(
      Rect.fromCenter(center: shadowCenter.translate(0, 6), width: w * 0.85, height: w * 0.16),
      Paint()
        ..color = AppColors.espresso.withValues(alpha: .18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );

    final hNorm = h / (w * 0.5);
    double yOf(double t) => (t - 0.5) * hNorm;

    // فتحة المبخرة (داخلها داكن) تُرسم أولًا ثم تغطيها الحافة الأمامية
    final lipR = _radius(1);
    final lipPath = Path();
    for (var j = 0; j <= _slices; j++) {
      final th = j / _slices * 2 * math.pi;
      final p = project(lipR * math.cos(th), yOf(1), lipR * math.sin(th)).$1;
      j == 0 ? lipPath.moveTo(p.dx, p.dy) : lipPath.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(lipPath, Paint()..color = Color.lerp(AppColors.espresso, base, .25)!);

    // اتجاه الضوء (من أعلى اليسار للأمام)
    const lx = -0.45, ly = 0.55, lz = 0.70;
    final faces = <_Face>[];
    final dark = Color.lerp(base, AppColors.espresso, .55)!;
    final light = Color.lerp(base, const Color(0xFFF2C9A8), .35)!;

    for (var i = 0; i < _rings; i++) {
      final t0 = i / _rings, t1 = (i + 1) / _rings;
      final r0 = _radius(t0), r1 = _radius(t1);
      final slope = (r1 - r0) / (yOf(t1) - yOf(t0)); // dr/dy
      final carved = t0 > 0.42 && t0 < 0.64; // حزام النقش
      for (var j = 0; j < _slices; j++) {
        final a0 = j / _slices * 2 * math.pi + angle;
        final a1 = (j + 1) / _slices * 2 * math.pi + angle;
        final am = (a0 + a1) / 2;

        // العمودي على السطح في فضاء الكاميرا
        var nx = math.cos(am), ny = -slope, nz = math.sin(am);
        final len = math.sqrt(nx * nx + ny * ny + nz * nz);
        nx /= len; ny /= len; nz /= len;
        final nyV = ny * cosE - nz * sinE;
        final nzV = ny * sinE + nz * cosE;
        if (nzV < -0.02) continue; // وجه خلفي

        final p00 = project(r0 * math.cos(a0), yOf(t0), r0 * math.sin(a0));
        final p01 = project(r0 * math.cos(a1), yOf(t0), r0 * math.sin(a1));
        final p11 = project(r1 * math.cos(a1), yOf(t1), r1 * math.sin(a1));
        final p10 = project(r1 * math.cos(a0), yOf(t1), r1 * math.sin(a0));

        final lambert = (nx * lx + nyV * ly + nzV * lz).clamp(0.0, 1.0);
        var c = Color.lerp(dark, light, 0.18 + 0.82 * lambert)!;

        // نقش هندسي (مثلثات متبادلة) محفور في الحزام الأوسط
        if (carved) {
          final band = ((t0 - 0.42) / 0.22 * 4).floor();
          final zig = (j + (band.isEven ? 0 : 2)) % 4 < 2;
          if (zig) c = Color.lerp(c, AppColors.espresso, .28)!;
        }
        // خطوط زعفرانية رفيعة حول الحزام
        if (i == 14 || i == 22) c = Color.lerp(c, AppColors.saffron, .55)!;

        final path = Path()
          ..moveTo(p00.$1.dx, p00.$1.dy)
          ..lineTo(p01.$1.dx, p01.$1.dy)
          ..lineTo(p11.$1.dx, p11.$1.dy)
          ..lineTo(p10.$1.dx, p10.$1.dy)
          ..close();
        faces.add(_Face(path, (p00.$2 + p11.$2) / 2, c));
      }
    }

    faces.sort((a, b) => a.depth.compareTo(b.depth));
    final paint = Paint()..isAntiAlias = true;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6;
    for (final f in faces) {
      canvas.drawPath(f.path, paint..color = f.color);
      canvas.drawPath(f.path, edge..color = f.color); // يسد الفراغات الدقيقة بين الأوجه
    }

    if (smoke) _paintSmoke(canvas, project(0, yOf(1), 0).$1, w);
  }

  /// دخان بخور: ثلاثة خيوط منحنية تتمايل وتتلاشى للأعلى
  void _paintSmoke(Canvas canvas, Offset top, double w) {
    for (var k = 0; k < 3; k++) {
      final phase = angle * 1.5 + k * 2.1;
      final path = Path()..moveTo(top.dx + (k - 1) * 6, top.dy - 4);
      for (var s = 1; s <= 12; s++) {
        final y = top.dy - 4 - s * w * 0.045;
        final x = top.dx + (k - 1) * 6 + math.sin(phase + s * 0.55) * (4 + s * 1.6);
        path.lineTo(x, y);
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [AppColors.inkMuted.withValues(alpha: .35), AppColors.inkMuted.withValues(alpha: 0)],
          ).createShader(Rect.fromLTWH(top.dx - 40, top.dy - w * 0.6, 80, w * 0.6))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LathePainter old) => old.angle != angle;
}
