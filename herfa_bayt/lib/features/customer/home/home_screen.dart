import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/herfa_motifs.dart';
import '../../../core/widgets/product_card.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/repositories/catalog_repository.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/session_controller.dart';
import '../../shared/widgets/header_actions.dart';
import 'ads_carousel.dart';

/// كل بيانات الرئيسية تُحمّل معًا بالتوازي
class _HomeData {
  _HomeData(this.ads, this.categories, this.offers, this.families, this.latest);
  final List<AdBanner> ads;
  final List<ProductCategory> categories;
  final List<Product> offers;
  final List<Family> families;
  final List<Product> latest;
}

/// الصفحة الرئيسية للعميل.
///
/// الترتيب: الترويسة (تحية + المدينة + أيقونات) ← البحث ← كاروسيل الإعلانات
/// ← التصنيفات ← عروض اليوم ← أسر مميزة ← وصل حديثًا.
/// مرتبط بـ: CatalogRepository، MarketingRepository، AdsCarousel، ProductCard، FamilyCard.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<_HomeData> _future = _load();

  Future<_HomeData> _load() async {
    final cityId = Provider.of<SessionController>(context, listen: false).profile?.cityId;
    final r = await Future.wait([
      Repos.marketing.liveAds(cityId: cityId),
      Repos.catalog.categories(),
      Repos.catalog.offerProducts(limit: 12),
      Repos.catalog.topFamilies(limit: 8),
      Repos.catalog.products(const ProductFilter()),
    ]);
    return _HomeData(
      r[0] as List<AdBanner>,
      r[1] as List<ProductCategory>,
      r[2] as List<Product>,
      r[3] as List<Family>,
      r[4] as List<Product>,
    );
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'صباح الخير';
    if (h < 18) return 'مساء النور';
    return 'مساء الخير';
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final name = session.profile?.displayName ?? '';
    final city = session.cityName(session.profile?.cityId);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.terracotta,
          onRefresh: _refresh,
          child: CustomScrollView(slivers: [
            // ---------- الترويسة ----------
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('$_greeting${name.isEmpty ? '' : '، $name'}', style: context.text.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Row(children: [
                        const Icon(Icons.place_outlined, size: 14, color: AppColors.terracotta),
                        const SizedBox(width: 2),
                        Text(city.isEmpty ? 'كل المدن' : city, style: context.text.bodySmall),
                      ]),
                    ]),
                  ),
                  const ChatsButton(),
                  const NotificationBell(),
                  const CartButton(),
                ]),
              ),
            ),
            // ---------- البحث ----------
            SliverToBoxAdapter(
              child: Padding(
                padding: Insets.screen.copyWith(top: 14, bottom: 18),
                child: GestureDetector(
                  onTap: () => context.push('/search'),
                  child: Container(
                    height: 50,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(color: context.colors.surface, borderRadius: Radii.field, border: Border.all(color: context.line)),
                    child: Row(children: [
                      Icon(Icons.search_rounded, color: context.muted),
                      const SizedBox(width: 10),
                      Expanded(child: Text('ابحث عن بنت الصحن، بخور، شال مطرز…', style: context.text.bodyMedium?.copyWith(color: context.muted))),
                      const Icon(Icons.tune_rounded, size: 20, color: AppColors.terracotta),
                    ]),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: FutureBuilder<_HomeData>(
                future: _future,
                builder: (context, snap) {
                  if (snap.hasError) {
                    return SizedBox(
                      height: 400,
                      child: EmptyState(icon: Icons.wifi_off_rounded, title: 'تعذر التحميل', message: 'تحقق من الاتصال', actionLabel: 'إعادة المحاولة', onAction: _refresh),
                    );
                  }
                  if (!snap.hasData) return const _HomeSkeleton();
                  return _HomeBody(data: snap.data!);
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _HomeBody extends StatelessWidget {
  const _HomeBody({required this.data});
  final _HomeData data;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (data.ads.isNotEmpty) AdsCarousel(ads: data.ads),

        // ---------- التصنيفات ----------
        SectionHeader(index: '٠١', title: 'التصنيفات'),
        SizedBox(
          height: 104,
          child: ListView.separated(
            padding: Insets.screen,
            scrollDirection: Axis.horizontal,
            itemCount: data.categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (_, i) => _CategoryChip(category: data.categories[i], index: i),
          ),
        ),

        // ---------- عروض اليوم ----------
        if (data.offers.isNotEmpty) ...[
          SectionHeader(index: '٠٢', title: 'عروض اليوم', action: 'عرض الكل', onAction: () => context.push('/offers')),
          SizedBox(
            height: 262,
            child: ListView.separated(
              padding: Insets.screen,
              scrollDirection: Axis.horizontal,
              itemCount: data.offers.length,
              separatorBuilder: (_, __) => const SizedBox(width: 14),
              itemBuilder: (_, i) => _OfferTile(product: data.offers[i], index: i),
            ),
          ),
        ],

        // ---------- أسر مميزة ----------
        if (data.families.isNotEmpty) ...[
          SectionHeader(index: '٠٣', title: 'أسر مميزة'),
          SizedBox(
            height: 232,
            child: ListView.separated(
              padding: Insets.screen,
              scrollDirection: Axis.horizontal,
              itemCount: data.families.length,
              separatorBuilder: (_, __) => const SizedBox(width: 14),
              itemBuilder: (_, i) => FamilyCard(family: data.families[i]),
            ),
          ),
        ],

        // ---------- وصل حديثًا ----------
        SectionHeader(index: '٠٤', title: 'وصل حديثًا', action: 'المزيد', onAction: () => context.push('/search')),
        if (data.latest.isEmpty)
          const EmptyState(title: 'لا توجد منتجات بعد', message: 'ستظهر هنا منتجات الأسر فور اعتمادها')
        else
          ProductGrid(products: data.latest.take(8).toList()),
        Padding(padding: Insets.screen.copyWith(bottom: 24), child: const SaduBand(height: 12, opacity: .5)),
      ]);
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.category, required this.index});
  final ProductCategory category;
  final int index;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => context.push('/category/${category.id}', extra: category),
        child: SizedBox(
          width: 74,
          child: Column(children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: category.color.withValues(alpha: context.isDark ? .2 : .10),
                shape: BoxShape.circle,
                border: Border.all(color: category.color.withValues(alpha: .25)),
              ),
              child: Center(child: CategoryGlyph(iconKey: category.icon, color: category.color)),
            ),
            const SizedBox(height: 8),
            Text(category.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelMedium?.copyWith(color: context.colors.onSurface)),
          ]),
        ),
      ).animate(delay: (50 * index).ms).fadeIn().scaleXY(begin: .85, curve: Curves.easeOutBack);
}

/// بطاقة "عروض اليوم": بطاقة المنتج + شريط الكمية المتبقية أو الوقت
class _OfferTile extends StatelessWidget {
  const _OfferTile({required this.product, required this.index});
  final Product product;
  final int index;

  @override
  Widget build(BuildContext context) {
    final o = product.offer!;
    return SizedBox(
      width: 160,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ProductCard(product: product, width: 160, tilt: true, index: index),
        const SizedBox(height: 6),
        if (o.remainingQty != null)
          Text('متبقي ${o.remainingQty} قطعة', style: context.text.labelMedium?.copyWith(color: AppColors.terracottaDeep))
        else
          CountdownText(until: o.endAt, prefix: '⏱ ', style: context.text.labelMedium),
      ]),
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();
  @override
  Widget build(BuildContext context) => Padding(
        padding: Insets.screen,
        child: Column(children: [
          const AspectRatio(aspectRatio: 16 / 9, child: Skeleton(radius: Radii.banner)),
          const SizedBox(height: 28),
          Row(children: List.generate(4, (_) => const Expanded(child: Padding(padding: EdgeInsets.all(6), child: AspectRatio(aspectRatio: 1, child: Skeleton(radius: BorderRadius.all(Radius.circular(99)))))))),
          const SizedBox(height: 20),
          const SizedBox(height: 220, child: Row(children: [Expanded(child: Skeleton()), SizedBox(width: 14), Expanded(child: Skeleton())])),
        ]),
      );
}
