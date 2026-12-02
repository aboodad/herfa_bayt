import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/repositories/repos.dart';

/// طابور مراجعة المنتجات — الخطوة 3 من دورة المراجعة (قرار الأدمن).
///
/// يعرض المنتجات الجديدة والتعديلات المعلقة على منتجات منشورة.
/// في حالة التعديل يعرض مقارنة "الحالي ← المقترح" لكل حقل تغيّر.
/// الاعتماد ينشر فورًا، والرفض يطلب سببًا يصل للأسرة في إشعار.
/// مرتبط بـ: AdminRepository.productQueue / moderateProduct، الدالة moderate_product.
class ProductReviewScreen extends StatefulWidget {
  const ProductReviewScreen({super.key});

  @override
  State<ProductReviewScreen> createState() => _ProductReviewScreenState();
}

class _ProductReviewScreenState extends State<ProductReviewScreen> {
  late Future<List<Product>> _future = Repos.admin.productQueue();
  void _reload() => setState(() => _future = Repos.admin.productQueue());

  Future<void> _decide(Product p, bool approve) async {
    String? reason;
    if (!approve) {
      reason = await askReason(
        context,
        title: 'سبب الرفض',
        quick: const ['الصور غير واضحة', 'السعر غير منطقي', 'الوصف غير كافٍ', 'التصنيف غير صحيح', 'منتج مخالف للسياسات'],
      );
      if (reason == null) return;
    }
    try {
      await Repos.admin.moderateProduct(p.id, approve, reason: reason);
      if (mounted) Toast.show(context, approve ? 'تم النشر وإشعار الأسرة' : 'تم الرفض وإشعار الأسرة');
      _reload();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: () async => _reload(),
        child: AsyncView<List<Product>>(
          future: _future,
          onRetry: _reload,
          isEmpty: (l) => l.isEmpty,
          empty: const EmptyState(icon: Icons.task_alt_rounded, title: 'الطابور فارغ', message: 'لا توجد منتجات بانتظار المراجعة'),
          builder: (list) => ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 16),
            itemBuilder: (_, i) => _ReviewCard(product: list[i], onDecide: (a) => _decide(list[i], a)).animate(delay: (50 * i).ms).fadeIn().slideY(begin: .05),
          ),
        ),
      );
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.product, required this.onDecide});
  final Product product;
  final Future<void> Function(bool approve) onDecide;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final pc = p.pendingChanges;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            StatusPill(label: pc != null ? 'تعديل على منتج منشور' : 'منتج جديد', color: pc != null ? AppColors.info : AppColors.warning),
            const Spacer(),
            Text(p.familyName ?? '', style: context.text.titleSmall),
          ]),
          const SizedBox(height: 12),
          SizedBox(
            height: 110,
            child: p.images.isEmpty
                ? const SizedBox(width: 110, child: HerfaImage())
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: p.images.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) => SizedBox(width: 110, child: HerfaImage(url: p.images[i], radius: Radii.field)),
                  ),
          ),
          const SizedBox(height: 12),
          if (pc == null) ...[
            Text(p.name, style: context.text.titleLarge),
            const SizedBox(height: 4),
            Text('${p.categoryName ?? ''} • ${Fmt.price(p.price)}${p.prepTimeText != null ? ' • تجهيز ${p.prepTimeText}' : ''}', style: context.text.bodyMedium),
            if (p.description?.isNotEmpty ?? false) ...[const SizedBox(height: 8), Text(p.description!, style: context.text.bodyMedium)],
          ] else ...[
            Text(p.name, style: context.text.titleLarge),
            const SizedBox(height: 8),
            _Diff('الاسم', p.name, pc['name']),
            _Diff('السعر', Fmt.price(p.price), pc['price'] == null ? null : Fmt.price((pc['price'] as num).toDouble())),
            _Diff('الوصف', p.description, pc['description']),
            _Diff('مدة التجهيز', p.prepTimeText, pc['prep_time_text']),
            if ('${pc['category_id']}' != '${p.categoryId}') _Diff('التصنيف', p.categoryName, 'تصنيف رقم ${pc['category_id']}'),
          ],
          if (p.variants.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, children: [for (final v in p.variants) Chip(label: Text('${v.name}: ${Fmt.price(v.price)}'))]),
          ],
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: BusyButton(label: 'اعتماد ونشر', icon: Icons.check_rounded, color: AppColors.success, onPressed: () => onDecide(true))),
            const SizedBox(width: 10),
            Expanded(child: BusyButton(label: 'رفض مع السبب', outlined: true, onPressed: () => onDecide(false))),
          ]),
        ]),
      ),
    );
  }
}

/// سطر مقارنة: القيمة الحالية مشطوبة ← القيمة المقترحة
class _Diff extends StatelessWidget {
  const _Diff(this.label, this.current, this.proposed);
  final String label;
  final String? current;
  final String? proposed;

  @override
  Widget build(BuildContext context) {
    if ((current ?? '') == (proposed ?? '')) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 90, child: Text(label, style: context.text.bodySmall)),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(current ?? '—', style: context.text.bodySmall?.copyWith(decoration: TextDecoration.lineThrough)),
            Text(proposed ?? '—', style: context.text.bodyMedium?.copyWith(color: AppColors.success, fontWeight: FontWeight.w600)),
          ]),
        ),
      ]),
    );
  }
}
