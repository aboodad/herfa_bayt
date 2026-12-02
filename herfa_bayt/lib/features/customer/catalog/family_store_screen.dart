import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/herfa_motifs.dart';
import '../../../core/widgets/product_card.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/models/enums.dart';
import '../../../data/repositories/catalog_repository.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/session_controller.dart';
import '../../shared/report_sheet.dart';
import '../../shared/widgets/header_actions.dart';
import 'product_details_screen.dart';

/// الصفحة العامة لمتجر الأسرة: الغلاف، الشعار، النبذة، قصة الأسرة، أوقات العمل،
/// التوصيل، المتابعة، المراسلة، والمنتجات والتقييمات في تبويبين.
/// مرتبط بـ: CatalogRepository.familyById، CustomerRepository.setFollow، ChatRepository.start.
class FamilyStoreScreen extends StatefulWidget {
  const FamilyStoreScreen({super.key, required this.familyId});
  final String familyId;

  @override
  State<FamilyStoreScreen> createState() => _FamilyStoreScreenState();
}

class _FamilyStoreScreenState extends State<FamilyStoreScreen> {
  late final Future<Family?> _family = Repos.catalog.familyById(widget.familyId);
  late final Future<List<Product>> _products = Repos.catalog.products(ProductFilter(familyId: widget.familyId));
  late final Future<List<Review>> _reviews = Repos.catalog.familyReviews(widget.familyId);
  bool? _following;

  @override
  void initState() {
    super.initState();
    final s = Provider.of<SessionController>(context, listen: false);
    if (s.role == UserRole.customer && !s.isGuest) {
      Repos.customer.isFollowing(widget.familyId).then((v) => mounted ? setState(() => _following = v) : null);
    }
  }

  Future<void> _toggleFollow() async {
    final next = !(_following ?? false);
    setState(() => _following = next);
    try {
      await Repos.customer.setFollow(widget.familyId, next);
    } catch (e) {
      setState(() => _following = !next);
      if (mounted) Toast.error(context, e);
    }
  }

  Future<void> _chat() async {
    if (Provider.of<SessionController>(context, listen: false).isGuest) return context.push('/upgrade').then((_) {});
    try {
      final id = await Repos.chat.start(type: ConversationType.customerFamily, familyId: widget.familyId);
      if (mounted) context.push('/chat/$id');
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCustomer = context.select<SessionController, bool>((s) => s.role == UserRole.customer);
    return FutureBuilder<Family?>(
      future: _family,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const Scaffold(body: AppLoader());
        final f = snap.data;
        if (f == null) return Scaffold(appBar: AppBar(), body: const EmptyState(title: 'المتجر غير متاح'));
        final city = f.cityName ?? Provider.of<SessionController>(context, listen: false).cityName(f.cityId);

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            body: NestedScrollView(
              headerSliverBuilder: (_, __) => [
                SliverAppBar(
                  pinned: true,
                  expandedHeight: 190,
                  title: Text(f.storeName),
                  actions: [
                    if (isCustomer) const CartButton(),
                    PopupMenuButton<String>(
                      onSelected: (_) => showReportSheet(context, target: ReportTarget.family, targetId: f.id),
                      itemBuilder: (_) => const [PopupMenuItem(value: 'r', child: Text('إبلاغ عن المتجر'))],
                    ),
                  ],
                  flexibleSpace: FlexibleSpaceBar(
                    background: Stack(fit: StackFit.expand, children: [
                      HerfaImage(url: f.coverUrl, radius: BorderRadius.zero, tint: AppColors.clay),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [AppColors.espresso.withValues(alpha: .5), Colors.transparent],
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: Insets.screen.copyWith(top: 16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        AppAvatar(url: f.avatarUrl, name: f.storeName, size: 64),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Flexible(child: Text(f.storeName, style: context.text.titleLarge, overflow: TextOverflow.ellipsis)),
                              const SizedBox(width: 4),
                              const Icon(Icons.verified_rounded, size: 18, color: AppColors.indigo),
                            ]),
                            Text(city, style: context.text.bodySmall),
                            const SizedBox(height: 4),
                            StatusPill(
                              label: f.isOpen ? 'مفتوح • ${f.workingFrom} - ${f.workingTo}' : 'مغلق الآن',
                              color: f.isOpen ? AppColors.success : AppColors.error,
                              dense: true,
                            ),
                          ]),
                        ),
                      ]),
                      const SizedBox(height: 14),
                      if (f.bio?.isNotEmpty ?? false) Text(f.bio!, style: context.text.bodyLarge),
                      const SizedBox(height: 14),
                      // أرقام المتجر
                      Row(children: [
                        _Stat(value: f.ratingCount > 0 ? f.ratingAvg.toStringAsFixed(1) : '—', label: 'التقييم'),
                        _Stat(value: Fmt.number(f.ordersCount), label: 'طلب مكتمل'),
                        _Stat(
                          value: f.offersDelivery ? (f.deliveryFee == 0 ? 'مجاني' : Fmt.price(f.deliveryFee)) : '—',
                          label: f.offersDelivery ? 'التوصيل' : 'استلام فقط',
                        ),
                      ]),
                      if (isCustomer) ...[
                        const SizedBox(height: 16),
                        Row(children: [
                          Expanded(
                            child: _following == null
                                ? const SizedBox()
                                : (_following!
                                    ? OutlinedButton.icon(onPressed: _toggleFollow, icon: const Icon(Icons.check_rounded), label: const Text('تتابعها'))
                                    : FilledButton.icon(onPressed: _toggleFollow, icon: const Icon(Icons.add_rounded), label: const Text('متابعة'))),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(onPressed: _chat, icon: const Icon(Icons.chat_bubble_outline_rounded), label: const Text('مراسلة')),
                          ),
                        ]),
                      ],
                      if (f.story?.isNotEmpty ?? false) ...[
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(color: AppColors.saffron.withValues(alpha: .10), borderRadius: Radii.card),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              const OctaStar(size: 12),
                              const SizedBox(width: 8),
                              Text('حكاية الأسرة', style: context.text.titleSmall),
                            ]),
                            const SizedBox(height: 8),
                            Text(f.story!, style: context.text.bodyMedium),
                          ]),
                        ),
                      ],
                      const SizedBox(height: 8),
                    ]),
                  ),
                ),
                SliverPersistentHeader(pinned: true, delegate: _TabsHeader(context.theme.scaffoldBackgroundColor)),
              ],
              body: TabBarView(children: [
                AsyncView<List<Product>>(
                  future: _products,
                  isEmpty: (l) => l.isEmpty,
                  empty: const EmptyState(title: 'لا توجد منتجات منشورة بعد'),
                  builder: (list) => ProductGrid(products: list, shrinkWrap: false),
                ),
                AsyncView<List<Review>>(
                  future: _reviews,
                  isEmpty: (l) => l.isEmpty,
                  empty: const EmptyState(icon: Icons.star_outline_rounded, title: 'لا توجد تقييمات بعد'),
                  builder: (list) => ListView(padding: Insets.screen, children: [for (final r in list) ReviewTile(review: r)]),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          margin: const EdgeInsetsDirectional.only(end: 8),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(border: Border.all(color: context.line), borderRadius: Radii.field),
          child: Column(children: [
            Text(value, style: context.text.titleMedium, maxLines: 1),
            Text(label, style: context.text.bodySmall),
          ]),
        ),
      );
}

class _TabsHeader extends SliverPersistentHeaderDelegate {
  _TabsHeader(this.bg);
  final Color bg;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => Container(
        color: bg,
        child: const TabBar(tabs: [Tab(text: 'المنتجات'), Tab(text: 'التقييمات')]),
      );

  @override
  double get maxExtent => 48;
  @override
  double get minExtent => 48;
  @override
  bool shouldRebuild(covariant _TabsHeader old) => old.bg != bg;
}
