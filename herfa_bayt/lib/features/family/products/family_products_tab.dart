import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/models/enums.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/session_controller.dart';

/// منتجات الأسرة مع حالة المراجعة لكل منتج (قيد المراجعة / منشور / مرفوض + السبب)
/// وتبديل سريع للتوفر (لا يحتاج مراجعة)، وتعديل وحذف.
/// مرتبط بـ: FamilyRepository، دورة مراجعة المنتجات.
class FamilyProductsTab extends StatefulWidget {
  const FamilyProductsTab({super.key});

  @override
  State<FamilyProductsTab> createState() => _FamilyProductsTabState();
}

class _FamilyProductsTabState extends State<FamilyProductsTab> {
  late final String _familyId = Provider.of<SessionController>(context, listen: false).myFamily!.id;
  late Future<List<Product>> _future = Repos.family.myProducts(_familyId);
  void _reload() => setState(() => _future = Repos.family.myProducts(_familyId));

  Future<void> _openForm([Product? p]) async {
    await context.push('/family/product-form', extra: p);
    _reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('منتجاتي')),
        floatingActionButton: FloatingActionButton.extended(onPressed: _openForm, icon: const Icon(Icons.add_rounded), label: const Text('منتج جديد')),
        body: RefreshIndicator(
          onRefresh: () async => _reload(),
          child: AsyncView<List<Product>>(
            future: _future,
            onRetry: _reload,
            isEmpty: (l) => l.isEmpty,
            empty: EmptyState(title: 'لم تضف منتجات بعد', message: 'كل منتج يُراجع من الإدارة قبل ظهوره للعملاء', actionLabel: 'أضف أول منتج', onAction: _openForm),
            builder: (list) => ListView.separated(
              padding: Insets.screen.copyWith(top: 8, bottom: 96),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) => _ProductRow(product: list[i], onEdit: () => _openForm(list[i]), onChanged: _reload)
                  .animate(delay: (40 * i).ms)
                  .fadeIn()
                  .slideY(begin: .08),
            ),
          ),
        ),
      );
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({required this.product, required this.onEdit, required this.onChanged});
  final Product product;
  final VoidCallback onEdit;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final p = product;
    return Card(
      child: InkWell(
        borderRadius: Radii.card,
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 72, height: 72, child: HerfaImage(url: p.coverImage, radius: Radii.field)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.name, style: context.text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  PriceTag(price: p.price),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    StatusPill(label: p.moderationStatus.label, color: p.moderationStatus.color, dense: true),
                    if (p.hasPendingChanges) const StatusPill(label: 'تعديل قيد المراجعة', color: AppColors.warning, dense: true),
                    if (p.hasOffer) StatusPill(label: p.offer!.label, color: AppColors.terracotta, dense: true),
                  ]),
                ]),
              ),
              Column(children: [
                Switch(
                  value: p.isAvailable,
                  onChanged: (v) async {
                    try {
                      await Repos.family.setAvailability(p.id, v);
                      onChanged();
                    } catch (e) {
                      if (context.mounted) Toast.error(context, e);
                    }
                  },
                ),
                Text(p.isAvailable ? 'متوفر' : 'نفد', style: context.text.bodySmall),
              ]),
            ]),
            if (p.moderationStatus == ModerationStatus.rejected || (p.rejectionReason != null && p.moderationStatus == ModerationStatus.approved)) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: AppColors.error.withValues(alpha: .07), borderRadius: Radii.field),
                child: Text('ملاحظة الإدارة: ${p.rejectionReason ?? 'غير محدد'}', style: context.text.bodySmall?.copyWith(color: AppColors.error)),
              ),
            ],
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton.icon(onPressed: onEdit, icon: const Icon(Icons.edit_outlined, size: 18), label: Text(p.moderationStatus == ModerationStatus.rejected ? 'تعديل وإعادة إرسال' : 'تعديل')),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                onPressed: () async {
                  if (!await confirmAction(context, title: 'حذف "${p.name}"؟', danger: true, confirm: 'حذف')) return;
                  try {
                    await Repos.family.deleteProduct(p.id);
                    onChanged();
                  } catch (e) {
                    if (context.mounted) Toast.error(context, e);
                  }
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('حذف'),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
