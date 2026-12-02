import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/error_mapper.dart';
import '../utils/formatters.dart';
import 'herfa_motifs.dart';

/// عناصر واجهة مشتركة صغيرة يُعاد استخدامها في كل الشاشات.

// =====================================================================
// صورة من الشبكة مع بديل مرسوم بدل الصورة الفارغة
// =====================================================================
/// تعرض الصورة مع تخزين مؤقت (cached_network_image)، وإذا لم توجد صورة
/// تعرض بديلًا مرسومًا (نقش + رمز التصنيف) بدل مربع رمادي.
/// مرتبط بـ: بطاقات المنتجات والأسر والإعلانات.
class HerfaImage extends StatelessWidget {
  const HerfaImage({super.key, this.url, this.radius = Radii.card, this.iconKey, this.tint, this.fit = BoxFit.cover});
  final String? url;
  final BorderRadius radius;
  final String? iconKey;
  final Color? tint;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final placeholder = _Placeholder(iconKey: iconKey, tint: tint ?? AppColors.terracotta);
    return ClipRRect(
      borderRadius: radius,
      child: (url == null || url!.isEmpty)
          ? placeholder
          : CachedNetworkImage(
              imageUrl: url!,
              fit: fit,
              fadeInDuration: const Duration(milliseconds: 250),
              placeholder: (_, __) => const Skeleton(),
              errorWidget: (_, __, ___) => placeholder,
            ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({this.iconKey, required this.tint});
  final String? iconKey;
  final Color tint;

  @override
  Widget build(BuildContext context) => Container(
        color: Color.lerp(context.colors.surface, tint, context.isDark ? .18 : .10),
        child: Stack(fit: StackFit.expand, children: [
          Opacity(opacity: .55, child: LatticeBackground(color: tint.withValues(alpha: .25), spacing: 22)),
          Center(
            child: iconKey == null
                ? VesselGlyph(size: 40, color: tint.withValues(alpha: .55), filled: false)
                : CategoryGlyph(iconKey: iconKey!, color: tint.withValues(alpha: .65), size: 38),
          ),
        ]),
      );
}

// =====================================================================
// هيكل تحميل (Skeleton) بلون البيج بدل مؤشر الدوران
// =====================================================================
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.height, this.width, this.radius = Radii.field});
  final double? height;
  final double? width;
  final BorderRadius radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = context.line;
    final hi = context.isDark ? AppColors.nightSurface : AppColors.cream;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(
          borderRadius: widget.radius,
          gradient: LinearGradient(
            begin: Alignment(-1 + 3 * _c.value, 0),
            end: Alignment(1 + 3 * _c.value, 0),
            colors: [base, hi, base],
          ),
        ),
      ),
    );
  }
}

/// قائمة هياكل تحميل لشبكة منتجات
class SkeletonGrid extends StatelessWidget {
  const SkeletonGrid({super.key, this.count = 6});
  final int count;
  @override
  Widget build(BuildContext context) => GridView.builder(
        padding: Insets.screen.copyWith(top: 12),
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 16, crossAxisSpacing: 14, childAspectRatio: .66),
        itemCount: count,
        itemBuilder: (_, __) => const Skeleton(radius: Radii.card),
      );
}

// =====================================================================
// عنوان قسم بأسلوب تحريري: رقم صغير + عنوان + خط رفيع + زر "الكل"
// =====================================================================
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.index, this.action, this.onAction, this.padding});
  final String title;
  final String? index; // مثل "٠١"
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding ?? Insets.screen.copyWith(top: 28, bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (index != null) ...[
              Text(index!, style: context.text.labelMedium?.copyWith(color: AppColors.terracotta, fontWeight: FontWeight.w800)),
              const SizedBox(width: 8),
            ],
            Text(title, style: context.text.titleLarge),
            const SizedBox(width: 12),
            Expanded(child: Divider(color: context.line)),
            if (action != null)
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(padding: const EdgeInsetsDirectional.only(start: 10), minimumSize: Size.zero),
                child: Text(action!),
              ),
          ],
        ),
      );
}

// =====================================================================
// السعر (مع السعر القديم مشطوبًا عند وجود عرض)
// =====================================================================
class PriceTag extends StatelessWidget {
  const PriceTag({super.key, required this.price, this.oldPrice, this.large = false});
  final double price;
  final double? oldPrice;
  final bool large;

  @override
  Widget build(BuildContext context) => Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        children: [
          Text(
            Fmt.price(price),
            style: (large ? context.text.titleLarge : context.text.titleSmall)?.copyWith(
              color: context.isDark ? AppColors.terracottaNight : AppColors.terracottaDeep,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (oldPrice != null && oldPrice! > price)
            Text(Fmt.price(oldPrice!),
                style: context.text.bodySmall?.copyWith(decoration: TextDecoration.lineThrough, decorationColor: context.muted)),
        ],
      );
}

// =====================================================================
// شارة حالة ملونة (حالة الطلب، المراجعة، ...)
// =====================================================================
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.color, this.dense = false});
  final String label;
  final Color color;
  final bool dense;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 10, vertical: dense ? 2 : 4),
        decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: Radii.pill),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(label, style: context.text.labelMedium?.copyWith(color: color, fontSize: dense ? 11 : 12)),
        ]),
      );
}

// =====================================================================
// نجوم التقييم
// =====================================================================
class RatingStars extends StatelessWidget {
  const RatingStars({super.key, required this.value, this.count, this.size = 14, this.onChanged});
  final double value;
  final int? count;
  final double size;
  final ValueChanged<int>? onChanged; // عند تمريرها تصبح النجوم قابلة للاختيار

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++)
          GestureDetector(
            onTap: onChanged == null ? null : () => onChanged!(i),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: onChanged == null ? 0 : 4),
              child: Icon(
                value >= i ? Icons.star_rounded : (value >= i - .5 ? Icons.star_half_rounded : Icons.star_outline_rounded),
                size: size,
                color: AppColors.saffron,
              ),
            ),
          ),
        if (count != null) ...[
          const SizedBox(width: 4),
          Text('${value.toStringAsFixed(1)} (${Fmt.number(count!)})', style: context.text.bodySmall),
        ],
      ]);
}

// =====================================================================
// حالة فارغة / خطأ
// =====================================================================
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, this.message, this.icon, this.actionLabel, this.onAction});
  final String title;
  final String? message;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: context.line, width: 1.4)),
              child: Center(
                child: icon == null ? const VesselGlyph(size: 38, filled: false) : Icon(icon, size: 34, color: AppColors.terracotta),
              ),
            ),
            const SizedBox(height: 18),
            Text(title, style: context.text.titleMedium, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(message!, style: context.text.bodyMedium?.copyWith(color: context.muted), textAlign: TextAlign.center),
            ],
            if (actionLabel != null) ...[
              const SizedBox(height: 18),
              OutlinedButton(
                onPressed: onAction,
                style: OutlinedButton.styleFrom(minimumSize: const Size(160, 46)),
                child: Text(actionLabel!),
              ),
            ],
          ]),
        ).animate().fadeIn(duration: 350.ms).slideY(begin: .06),
      );
}

// =====================================================================
// عرض بيانات غير متزامنة (تحميل / خطأ مع إعادة المحاولة / فارغ / البيانات)
// =====================================================================
/// تغليف موحّد لـ FutureBuilder حتى لا نكرر نفس منطق التحميل والخطأ في كل شاشة.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.future,
    required this.builder,
    this.onRetry,
    this.isEmpty,
    this.empty,
    this.loading,
  });

  final Future<T> future;
  final Widget Function(T data) builder;
  final VoidCallback? onRetry;
  final bool Function(T data)? isEmpty;
  final Widget? empty;
  final Widget? loading;

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return loading ?? const Center(child: Padding(padding: EdgeInsets.all(40), child: _Loader()));
          }
          if (snap.hasError) {
            return EmptyState(
              icon: Icons.wifi_off_rounded,
              title: 'تعذر التحميل',
              message: ErrorMapper.message(snap.error!),
              actionLabel: onRetry == null ? null : 'إعادة المحاولة',
              onAction: onRetry,
            );
          }
          final data = snap.data as T;
          if (isEmpty?.call(data) ?? false) return empty ?? const EmptyState(title: 'لا توجد بيانات بعد');
          return builder(data);
        },
      );
}

/// مؤشر تحميل بنقاط ثلاث نابضة بألوان الهوية
class _Loader extends StatelessWidget {
  const _Loader();
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: [AppColors.terracotta, AppColors.saffron, AppColors.indigo][i], shape: BoxShape.circle),
            )
                .animate(onPlay: (c) => c.repeat(reverse: true), delay: (i * 140).ms)
                .scaleXY(begin: .6, end: 1.1, duration: 420.ms, curve: Curves.easeInOut),
        ],
      );
}

class AppLoader extends StatelessWidget {
  const AppLoader({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: _Loader());
}

// =====================================================================
// عداد تنازلي يتحدث كل ثانية (لبطاقات العروض المحدودة)
// =====================================================================
class CountdownText extends StatefulWidget {
  const CountdownText({super.key, required this.until, this.style, this.prefix = 'ينتهي خلال '});
  final DateTime until;
  final TextStyle? style;
  final String prefix;

  @override
  State<CountdownText> createState() => _CountdownTextState();
}

class _CountdownTextState extends State<CountdownText> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
        '${widget.prefix}${Fmt.countdown(widget.until.difference(DateTime.now()))}',
        style: (widget.style ?? context.text.labelMedium)?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      );
}

// =====================================================================
// عداد الكمية (+ / −)
// =====================================================================
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({super.key, required this.value, required this.onChanged, this.min = 1, this.max = 99});
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(border: Border.all(color: context.line), borderRadius: Radii.pill),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: value > min ? () => onChanged(value - 1) : (min == 0 ? null : () => onChanged(0)),
            icon: Icon(value <= 1 ? Icons.delete_outline_rounded : Icons.remove_rounded, size: 18),
          ),
          SizedBox(
            width: 26,
            child: Text(Fmt.number(value), textAlign: TextAlign.center, style: context.text.titleSmall),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: value < max ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add_rounded, size: 18),
          ),
        ]),
      );
}

// =====================================================================
// صورة رمزية دائرية (أسرة / مستخدم)
// =====================================================================
class AppAvatar extends StatelessWidget {
  const AppAvatar({super.key, this.url, required this.name, this.size = 44});
  final String? url;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: context.line, width: 1.5)),
        child: ClipOval(
          child: (url?.isNotEmpty ?? false)
              ? CachedNetworkImage(imageUrl: url!, fit: BoxFit.cover)
              : Container(
                  color: AppColors.terracotta.withValues(alpha: .12),
                  alignment: Alignment.center,
                  child: Text(
                    name.trim().isEmpty ? '؟' : name.trim().characters.first,
                    style: context.text.titleMedium?.copyWith(color: AppColors.terracottaDeep, fontSize: size * .4),
                  ),
                ),
        ),
      );
}

// =====================================================================
// مؤشر رقمي للوحات التحكم
// =====================================================================
class KpiTile extends StatelessWidget {
  const KpiTile({super.key, required this.label, required this.value, this.icon, this.color = AppColors.terracotta, this.onTap, this.highlight = false});
  final String label;
  final String value;
  final IconData? icon;
  final Color color;
  final VoidCallback? onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Material(
        color: highlight ? color : context.colors.surface,
        shape: RoundedRectangleBorder(borderRadius: Radii.card, side: BorderSide(color: highlight ? color : context.line)),
        child: InkWell(
          borderRadius: Radii.card,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Row(children: [
                if (icon != null) Icon(icon, size: 18, color: highlight ? Colors.white : color),
                const Spacer(),
                if (onTap != null) Icon(Icons.arrow_back_ios_new_rounded, size: 12, color: highlight ? Colors.white70 : context.muted),
              ]),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(value,
                    style: context.text.headlineSmall?.copyWith(
                        color: highlight ? Colors.white : null, fontFeatures: const [FontFeature.tabularFigures()])),
              ),
              Text(label, style: context.text.labelMedium?.copyWith(color: highlight ? Colors.white70 : null)),
            ]),
          ),
        ),
      );
}

// =====================================================================
// مخطط أعمدة بسيط مرسوم يدويًا (لوحات الإحصائيات) — بدون مكتبات رسوم
// =====================================================================
class BarsChart extends StatelessWidget {
  const BarsChart({super.key, required this.values, required this.labels, this.height = 150, this.color = AppColors.terracotta});
  final List<double> values;
  final List<String> labels;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final maxV = values.fold<double>(0, (m, v) => v > m ? v : m);
    return SizedBox(
      height: height + 34,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  if (values[i] > 0)
                    Text(Fmt.number(values[i]), style: context.text.labelMedium?.copyWith(fontSize: 10)),
                  const SizedBox(height: 4),
                  Container(
                    height: maxV == 0 ? 2 : (values[i] / maxV * height).clamp(2, height),
                    decoration: BoxDecoration(
                      color: i == values.length - 1 ? color : color.withValues(alpha: .35),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                    ),
                  ).animate().scaleY(begin: 0, alignment: Alignment.bottomCenter, duration: 500.ms, delay: (i * 40).ms, curve: Curves.easeOutCubic),
                  const SizedBox(height: 6),
                  Text(labels[i], style: context.text.labelMedium?.copyWith(fontSize: 10), maxLines: 1),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

// =====================================================================
// رسائل وحوارات سريعة
// =====================================================================
class Toast {
  Toast._();
  static void show(BuildContext context, String message, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Row(children: [
          Icon(error ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
              color: error ? AppColors.error : AppColors.saffron, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
        ]),
      ));
  }

  static void error(BuildContext context, Object e) => show(context, ErrorMapper.message(e), error: true);
}

/// نافذة تطلب سببًا نصيًا (رفض منتج، إلغاء طلب، ...). تعيد null عند الإلغاء
Future<String?> askReason(BuildContext context, {required String title, String hint = 'اكتب السبب', bool required = true, List<String> quick = const []}) {
  final ctrl = TextEditingController();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(ctx).bottom + 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: ctx.text.titleLarge),
        const SizedBox(height: 12),
        if (quick.isNotEmpty)
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final q in quick) ActionChip(label: Text(q), onPressed: () => ctrl.text = q),
          ]),
        const SizedBox(height: 12),
        TextField(controller: ctrl, maxLines: 3, autofocus: true, decoration: InputDecoration(hintText: hint)),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () {
            if (required && ctrl.text.trim().isEmpty) return;
            Navigator.pop(ctx, ctrl.text.trim());
          },
          child: const Text('تأكيد'),
        ),
      ]),
    ),
  );
}

/// نافذة تأكيد بسيطة
Future<bool> confirmAction(BuildContext context, {required String title, String? message, String confirm = 'تأكيد', bool danger = false}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: ctx.text.titleLarge),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('تراجع')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.error, minimumSize: const Size(100, 44)) : FilledButton.styleFrom(minimumSize: const Size(100, 44)),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// زر أساسي يعرض مؤشر تحميل أثناء تنفيذ عملية غير متزامنة ويمنع الضغط المزدوج
class BusyButton extends StatefulWidget {
  const BusyButton({super.key, required this.label, required this.onPressed, this.icon, this.color, this.outlined = false});
  final String label;
  final Future<void> Function()? onPressed;
  final IconData? icon;
  final Color? color;
  final bool outlined;

  @override
  State<BusyButton> createState() => _BusyButtonState();
}

class _BusyButtonState extends State<BusyButton> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      await widget.onPressed!();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final child = _busy
        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
        : Row(mainAxisSize: MainAxisSize.min, children: [
            if (widget.icon != null) ...[Icon(widget.icon, size: 20), const SizedBox(width: 8)],
            Flexible(child: Text(widget.label, overflow: TextOverflow.ellipsis)),
          ]);
    final onTap = (_busy || widget.onPressed == null) ? null : _run;
    if (widget.outlined) return OutlinedButton(onPressed: onTap, child: child);
    return FilledButton(
      onPressed: onTap,
      style: widget.color == null ? null : FilledButton.styleFrom(backgroundColor: widget.color),
      child: child,
    );
  }
}
