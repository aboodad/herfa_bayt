import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../data/models/catalog_models.dart';
import '../../state/favorites_controller.dart';
import '../../state/session_controller.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'common.dart';
import 'tilt_card.dart';

/// بطاقة منتج في الشبكات والقوائم الأفقية.
/// الصورة بأعلى، ثم الاسم، ثم اسم الأسرة بخط صغير، ثم السعر.
/// شارة الخصم بلون التيراكوتا في الزاوية، وزر قلب للمفضلة.
/// مرتبط بـ: الرئيسية، البحث، التصنيف، المفضلة، متجر الأسرة. الضغط ← صفحة المنتج.
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, this.width, this.tilt = false, this.index = 0});
  final Product product;
  final double? width;
  final bool tilt;
  final int index;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final card = GestureDetector(
      onTap: () => context.push('/product/${p.id}'),
      child: SizedBox(
        width: width,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: 1,
            child: Stack(fit: StackFit.expand, children: [
              HerfaImage(url: p.coverImage),
              if (p.hasOffer)
                PositionedDirectional(
                  top: 10,
                  start: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: const BoxDecoration(color: AppColors.terracotta, borderRadius: Radii.pill),
                    child: Text(p.offer!.label, style: context.text.labelMedium?.copyWith(color: Colors.white, fontSize: 11)),
                  ),
                ),
              if (!p.canOrder)
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(color: AppColors.espresso.withValues(alpha: .45), borderRadius: Radii.card),
                    alignment: Alignment.center,
                    child: Text(p.familyIsOpen ? 'غير متوفر' : 'المتجر مغلق',
                        style: context.text.labelLarge?.copyWith(color: Colors.white)),
                  ),
                ),
              PositionedDirectional(top: 6, end: 6, child: _FavButton(productId: p.id)),
            ]),
          ),
          const SizedBox(height: 10),
          Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall),
          const SizedBox(height: 2),
          Row(children: [
            Expanded(
              child: Text(p.familyName ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall),
            ),
            if (p.ratingCount > 0) ...[
              const Icon(Icons.star_rounded, size: 13, color: AppColors.saffron),
              Text(p.ratingAvg.toStringAsFixed(1), style: context.text.bodySmall),
            ],
          ]),
          const SizedBox(height: 4),
          PriceTag(price: p.finalPrice(), oldPrice: p.hasOffer ? p.price : null),
        ]),
      ),
    );
    final animated = card.animate(delay: (40 * (index % 8)).ms).fadeIn(duration: 380.ms).slideY(begin: .08, curve: Curves.easeOutCubic);
    return tilt ? TiltCard(borderRadius: Radii.card, glare: false, child: animated) : animated;
  }
}

class _FavButton extends StatelessWidget {
  const _FavButton({required this.productId});
  final String productId;

  @override
  Widget build(BuildContext context) {
    final isGuest = context.select<SessionController, bool>((s) => s.isGuest);
    final fav = context.watch<FavoritesController>().contains(productId);
    return Material(
      color: context.colors.surface.withValues(alpha: .92),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: isGuest
            ? () => Toast.show(context, 'سجّل حسابًا لحفظ المفضلة')
            : () => Provider.of<FavoritesController>(context, listen: false).toggle(productId),
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Icon(
              fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              key: ValueKey(fav),
              size: 18,
              color: fav ? AppColors.terracotta : context.muted,
            ),
          ),
        ),
      ),
    );
  }
}

/// شبكة منتجات بعمودين
class ProductGrid extends StatelessWidget {
  const ProductGrid({super.key, required this.products, this.shrinkWrap = true, this.controller});
  final List<Product> products;
  final bool shrinkWrap;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => GridView.builder(
        controller: controller,
        padding: Insets.screen.copyWith(top: 8, bottom: 24),
        shrinkWrap: shrinkWrap,
        physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 20,
          crossAxisSpacing: 14,
          childAspectRatio: .64,
        ),
        itemCount: products.length,
        itemBuilder: (_, i) => ProductCard(product: products[i], index: i),
      );
}

/// بطاقة أسرة منتجة: غلاف + صورة رمزية + اسم + مدينة + تقييم
/// مرتبط بـ: قسم "أسر مميزة" في الرئيسية. الضغط ← صفحة متجر الأسرة.
class FamilyCard extends StatelessWidget {
  const FamilyCard({super.key, required this.family, this.width = 230});
  final Family family;
  final double width;

  @override
  Widget build(BuildContext context) {
    final f = family;
    final city = f.cityName ?? Provider.of<SessionController>(context, listen: false).cityName(f.cityId);
    return TiltCard(
      borderRadius: Radii.card,
      child: GestureDetector(
        onTap: () => context.push('/family-store/${f.id}'),
        child: Container(
          width: width,
          decoration: BoxDecoration(color: context.colors.surface, borderRadius: Radii.card, border: Border.all(color: context.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              height: 92,
              child: HerfaImage(
                url: f.coverUrl,
                radius: const BorderRadius.vertical(top: Radius.circular(18)),
                tint: AppColors.clay,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Transform.translate(offset: const Offset(0, -22), child: AppAvatar(url: f.avatarUrl, name: f.storeName, size: 48)),
                Transform.translate(
                  offset: const Offset(0, -14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(f.storeName, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall),
                    const SizedBox(height: 2),
                    Text(f.bio ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall),
                    const SizedBox(height: 8),
                    Row(children: [
                      const Icon(Icons.place_outlined, size: 14, color: AppColors.inkMuted),
                      Text(' $city', style: context.text.bodySmall),
                      const Spacer(),
                      if (f.ratingCount > 0) ...[
                        const Icon(Icons.star_rounded, size: 14, color: AppColors.saffron),
                        Text(' ${f.ratingAvg.toStringAsFixed(1)}', style: context.text.bodySmall),
                      ] else
                        Text('${Fmt.number(f.ordersCount)} طلب', style: context.text.bodySmall),
                    ]),
                  ]),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
