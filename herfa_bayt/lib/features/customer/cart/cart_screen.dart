import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../state/cart_controller.dart';

/// السلة — الخطوة 1 من دورة الطلب (تجهيز السلة).
/// كل الأصناف من أسرة واحدة، مع تعديل الكمية والملاحظات والحذف بالسحب.
/// السعر هنا تقديري؛ السعر النهائي يحسبه الخادم عند الإرسال.
/// مرتبط بـ: CartController، شاشة إتمام الطلب.
class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartController>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('السلة'),
        actions: [
          if (!cart.isEmpty)
            TextButton(
              onPressed: () async {
                if (await confirmAction(context, title: 'إفراغ السلة؟', danger: true, confirm: 'إفراغ')) cart.clear();
              },
              child: const Text('إفراغ'),
            ),
        ],
      ),
      body: cart.isEmpty
          ? EmptyState(
              icon: Icons.shopping_bag_outlined,
              title: 'سلتك فارغة',
              message: 'أضف منتجات من أسرة واحدة لإرسال طلبك',
              actionLabel: 'تصفح المنتجات',
              onAction: () => context.pop(),
            )
          : ListView(padding: Insets.screen.copyWith(bottom: 24), children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.indigo.withValues(alpha: .08), borderRadius: Radii.field),
                child: Row(children: [
                  const Icon(Icons.storefront_outlined, color: AppColors.indigo),
                  const SizedBox(width: 10),
                  Expanded(child: Text('طلب من: ${cart.familyName}', style: context.text.titleSmall)),
                ]),
              ),
              const SizedBox(height: 8),
              for (final (i, item) in cart.items.indexed)
                Dismissible(
                  key: ValueKey(item.key),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: AlignmentDirectional.centerEnd,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    color: AppColors.error.withValues(alpha: .1),
                    child: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                  ),
                  onDismissed: (_) => cart.setQuantity(item, 0),
                  child: _CartRow(item: item).animate(delay: (50 * i).ms).fadeIn().slideX(begin: .05),
                ),
            ]),
      bottomNavigationBar: cart.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                decoration: BoxDecoration(color: context.colors.surface, border: Border(top: BorderSide(color: context.line))),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(children: [
                    Text('المجموع التقديري', style: context.text.bodyMedium),
                    const Spacer(),
                    Text(Fmt.price(cart.subtotal), style: context.text.titleLarge),
                  ]),
                  const SizedBox(height: 4),
                  Text('رسوم التوصيل والكوبونات تُحسب في الخطوة التالية', style: context.text.bodySmall),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: () => context.push('/checkout'), child: const Text('متابعة الطلب')),
                ]),
              ),
            ),
    );
  }
}

class _CartRow extends StatelessWidget {
  const _CartRow({required this.item});
  final CartItem item;

  @override
  Widget build(BuildContext context) {
    final cart = Provider.of<CartController>(context, listen: false);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 78, height: 78, child: HerfaImage(url: item.imageUrl, radius: Radii.field)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.productName, style: context.text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            if (item.variantName != null) Text(item.variantName!, style: context.text.bodySmall),
            const SizedBox(height: 4),
            PriceTag(price: item.unitPrice, oldPrice: item.originalPrice),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: () async {
                final notes = await askReason(context, title: 'ملاحظات التخصيص', hint: 'مثال: بدون سمسم', required: false);
                if (notes != null) cart.setNotes(item, notes);
              },
              child: Row(children: [
                const Icon(Icons.edit_note_rounded, size: 18, color: AppColors.terracotta),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    (item.notes?.isNotEmpty ?? false) ? item.notes! : 'أضف ملاحظة',
                    style: context.text.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ]),
            ),
          ]),
        ),
        QuantityStepper(value: item.quantity, min: 0, onChanged: (v) => cart.setQuantity(item, v)),
      ]),
    );
  }
}
