import 'package:flutter/material.dart';

/// بطاقة تميل ثلاثيًا عند اللمس (Matrix4 Perspective Tilt) مع لمعة ضوء تتبع الإصبع.
///
/// نستخدم Listener بدل GestureDetector حتى لا "تسرق" البطاقة حركة التمرير
/// من القوائم الأفقية والرأسية. عند رفع الإصبع تعود البطاقة لوضعها بحركة مرنة.
/// الميل محدود (maxTilt) ليبقى أنيقًا ولا يشتت.
/// مرتبط بـ: بطاقات الإعلانات، بطاقات المنتجات المميزة، بطاقة الأسرة.
class TiltCard extends StatefulWidget {
  const TiltCard({super.key, required this.child, this.maxTilt = 0.10, this.borderRadius, this.glare = true});

  final Widget child;
  final double maxTilt; // بالراديان (0.10 ≈ 6 درجات)
  final BorderRadius? borderRadius;
  final bool glare;

  @override
  State<TiltCard> createState() => _TiltCardState();
}

class _TiltCardState extends State<TiltCard> with SingleTickerProviderStateMixin {
  Offset _tilt = Offset.zero; // (-1..1, -1..1)
  Offset _glarePos = const Offset(.5, .2);
  late final AnimationController _back = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  Animation<Offset>? _backAnim;
  bool get _reduceMotion => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void initState() {
    super.initState();
    _back.addListener(() => setState(() => _tilt = _backAnim!.value));
  }

  @override
  void dispose() {
    _back.dispose();
    super.dispose();
  }

  void _update(Offset local, Size size) {
    if (_reduceMotion) return;
    _back.stop();
    final nx = (local.dx / size.width).clamp(0.0, 1.0);
    final ny = (local.dy / size.height).clamp(0.0, 1.0);
    setState(() {
      _tilt = Offset(nx * 2 - 1, ny * 2 - 1);
      _glarePos = Offset(nx, ny);
    });
  }

  void _release() {
    _backAnim = Tween(begin: _tilt, end: Offset.zero).animate(CurvedAnimation(parent: _back, curve: Curves.elasticOut));
    _back.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth.isFinite ? c.maxWidth : 300, c.maxHeight.isFinite ? c.maxHeight : 200);
      final m = Matrix4.identity()
        ..setEntry(3, 2, 0.0014) // المنظور
        ..rotateX(-_tilt.dy * widget.maxTilt)
        ..rotateY(_tilt.dx * widget.maxTilt);
      final intensity = (_tilt.distance / 1.4).clamp(0.0, 1.0);

      return Listener(
        onPointerDown: (e) => _update(e.localPosition, size),
        onPointerMove: (e) => _update(e.localPosition, size),
        onPointerUp: (_) => _release(),
        onPointerCancel: (_) => _release(),
        child: Transform(
          alignment: Alignment.center,
          transform: m,
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              widget.child,
              if (widget.glare)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ClipRRect(
                      borderRadius: widget.borderRadius ?? BorderRadius.zero,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: Alignment(_glarePos.dx * 2 - 1, _glarePos.dy * 2 - 1),
                            radius: 0.9,
                            colors: [Colors.white.withValues(alpha: .22 * intensity), Colors.white.withValues(alpha: 0)],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }
}
