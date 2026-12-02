import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/models/enums.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/cart_controller.dart';
import '../../../state/favorites_controller.dart';
import '../../../state/session_controller.dart';
import '../../shared/report_sheet.dart';
import '../../shared/widgets/header_actions.dart';

/// تفاصيل المنتج والتخصيص.
///
/// يعرض: معرض الصور، الأسرة، التقييم، الخيارات (الحجم/النكهة) بسعر كل خيار،
/// العرض الساري مع العد التنازلي، مدة التجهيز، الكمية، وملاحظات التخصيص.
/// الإضافة للسلة تحترم قاعدة "أسرة واحدة لكل طلب".
/// مرتبط بـ: CartController.add، ChatRepository.start (راسل الأسرة)، التقييمات، البلاغات.
class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen({super.key, required this.productId});
  final String productId;

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  late Future<Product?> _future = Repos.catalog.productById(widget.productId);
  late final Future<List<Review>> _reviews = Repos.catalog.productReviews(widget.productId);
  final _notes = TextEditingController();
  final _gallery = PageController();
  ProductVariant? _variant;
  int _qty = 1;
  int _image = 0;

  /// إضافة للسلة مع سؤال المستخدم إذا كانت السلة من أسرة أخرى
  Future<void> _addToCart(Product p) async {
    final cart = Provider.of<CartController>(context, listen: false);
    var result = cart.add(p, variant: _variant, quantity: _qty, notes: _notes.text.trim());
    if (result == AddResult.otherFamily) {
      final replace = await confirmAction(
        context,
        title: 'السلة من أسرة أخرى',
        message: 'كل طلب يُرسل لأسرة واحدة عبر واتساب. هل تريد إفراغ سلة "${cart.familyName}" وإضافة هذا المنتج؟',
        confirm: 'إفراغ وإضافة',
      );
      if (!replace) return;
      result = cart.add(p, variant: _variant, quantity: _qty, notes: _notes.text.trim(), replaceCart: true);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('أُضيف "${p.name}" إلى السلة'),
      action: SnackBarAction(label: 'السلة', onPressed: () => context.push('/cart')),
    ));
  }

  Future<void> _chat(Product p) async {
    if (Provider.of<SessionController>(context, listen: false).isGuest) {
      context.push('/upgrade');
      return;
    }
    try {
      final id = await Repos.chat.start(type: ConversationType.customerFamily, familyId: p.familyId, productId: p.id);
      if (mounted) context.push('/chat/$id');
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  void dispose() {
    _notes.dispose();
    _gallery.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isCustomer = context.select<SessionController, bool>((s) => s.role == UserRole.customer);
    return FutureBuilder<Product?>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const Scaffold(body: AppLoader());
        final p = snap.data;
        if (p == null) {
          return Scaffold(
            appBar: AppBar(),
            body: EmptyState(title: 'المنتج غير متاح', message: 'ربما أُخفي أو لم يُعتمد بعد', actionLabel: 'رجوع', onAction: () => context.pop()),
          );
        }
        _variant ??= p.variants.isEmpty ? null : p.variants.first;
        final unit = p.finalPrice(_variant);

        return Scaffold(
          body: CustomScrollView(slivers: [
            // ---------- معرض الصور ----------
            SliverAppBar(
              expandedHeight: MediaQuery.sizeOf(context).width,
              pinned: true,
              stretch: true,
              actions: [
                if (isCustomer) ...[
                  IconButton(
                    onPressed: () => Provider.of<FavoritesController>(context, listen: false).toggle(p.id),
                    icon: Icon(context.watch<FavoritesController>().contains(p.id) ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        color: AppColors.terracotta),
                  ),
                  const CartButton(),
                ],
                PopupMenuButton<String>(
                  onSelected: (_) => showReportSheet(context, target: ReportTarget.product, targetId: p.id),
                  itemBuilder: (_) => const [PopupMenuItem(value: 'report', child: Text('إبلاغ عن المنتج'))],
                ),
              ],
              flexibleSpace: FlexibleSpaceBar(
                background: Stack(fit: StackFit.expand, children: [
                  p.images.length <= 1
                        ? HerfaImage(url: p.coverImage, radius: BorderRadius.zero)
                        : PageView.builder(
                            controller: _gallery,
                            itemCount: p.images.length,
                            onPageChanged: (i) => setState(() => _image = i),
                            itemBuilder: (_, i) => HerfaImage(url: p.images[i], radius: BorderRadius.zero),
                          ),
                  if (p.images.length > 1)
                    Positioned(
                      bottom: 16,
                      left: 0,
                      right: 0,
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        for (var i = 0; i < p.images.length; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: i == _image ? 20 : 7,
                            height: 4,
                            decoration: BoxDecoration(color: i == _image ? Colors.white : Colors.white54, borderRadius: Radii.pill),
                          ),
                      ]),
                    ),
                ]),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: Insets.screen.copyWith(top: 20, bottom: 120),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // الأسرة
                  InkWell(
                    onTap: () => context.push('/family-store/${p.familyId}'),
                    child: Row(children: [
                      AppAvatar(url: p.familyAvatar, name: p.familyName ?? '', size: 32),
                      const SizedBox(width: 8),
                      Text(p.familyName ?? '', style: context.text.titleSmall),
                      const SizedBox(width: 4),
                      Icon(Icons.verified_rounded, size: 16, color: AppColors.indigo.withValues(alpha: .8)),
                      const Spacer(),
                      if (p.categoryName != null) StatusPill(label: p.categoryName!, color: AppColors.clay, dense: true),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  Text(p.name, style: context.text.headlineMedium).animate().fadeIn().slideY(begin: .2),
                  const SizedBox(height: 6),
                  if (p.ratingCount > 0) RatingStars(value: p.ratingAvg, count: p.ratingCount),
                  const SizedBox(height: 12),
                  PriceTag(price: unit, oldPrice: p.hasOffer ? p.basePrice(_variant) : null, large: true),

                  // العرض الساري
                  if (p.hasOffer) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: AppColors.terracotta.withValues(alpha: .08), borderRadius: Radii.field),
                      child: Row(children: [
                        const Icon(Icons.local_offer_outlined, color: AppColors.terracotta, size: 20),
                        const SizedBox(width: 8),
                        Text(p.offer!.label, style: context.text.titleSmall?.copyWith(color: AppColors.terracottaDeep)),
                        const Spacer(),
                        CountdownText(until: p.offer!.endAt),
                      ]),
                    ),
                  ],

                  // الخيارات
                  if (p.variants.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Text('اختر', style: context.text.titleSmall),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final v in p.variants)
                        ChoiceChip(
                          label: Text('${v.name}  •  ${Fmt.price(p.hasOffer ? p.offer!.apply(v.price) : v.price)}'),
                          selected: _variant?.id == v.id,
                          onSelected: (_) => setState(() => _variant = v),
                        ),
                    ]),
                  ],

                  // الوصف ومدة التجهيز
                  const SizedBox(height: 22),
                  if (p.description?.isNotEmpty ?? false) Text(p.description!, style: context.text.bodyLarge),
                  if (p.prepTimeText?.isNotEmpty ?? false) ...[
                    const SizedBox(height: 14),
                    Row(children: [
                      const Icon(Icons.schedule_rounded, size: 18, color: AppColors.indigo),
                      const SizedBox(width: 6),
                      Text('مدة التجهيز: ${p.prepTimeText}', style: context.text.bodyMedium),
                    ]),
                  ],
                  if (p.stockQty != null && p.stockQty! <= 5 && p.stockQty! > 0) ...[
                    const SizedBox(height: 8),
                    Text('متبقي ${p.stockQty} فقط', style: context.text.bodyMedium?.copyWith(color: AppColors.terracottaDeep)),
                  ],

                  // التخصيص والكمية
                  if (isCustomer && p.canOrder) ...[
                    const SizedBox(height: 22),
                    TextField(
                      controller: _notes,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'ملاحظات التخصيص (اختياري)',
                        hintText: 'مثال: بدون سمسم، الاسم على العلبة، لون التطريز…',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(children: [
                      Text('الكمية', style: context.text.titleSmall),
                      const Spacer(),
                      QuantityStepper(value: _qty, min: 1, max: p.stockQty ?? 50, onChanged: (v) => setState(() => _qty = v < 1 ? 1 : v)),
                    ]),
                  ],
                  if (isCustomer) ...[
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () => _chat(p),
                      icon: const Icon(Icons.chat_bubble_outline_rounded),
                      label: const Text('راسل الأسرة عن هذا المنتج'),
                    ),
                  ],

                  // التقييمات
                  const SizedBox(height: 28),
                  Text('آراء العملاء', style: context.text.titleLarge),
                  const SizedBox(height: 8),
                  FutureBuilder<List<Review>>(
                    future: _reviews,
                    builder: (_, s) {
                      final list = s.data ?? const <Review>[];
                      if (list.isEmpty) return Text('لا توجد تقييمات بعد', style: context.text.bodySmall);
                      return Column(children: [for (final r in list) ReviewTile(review: r)]);
                    },
                  ),
                ]),
              ),
            ),
          ]),
          // ---------- شريط الإضافة للسلة ----------
          bottomNavigationBar: !isCustomer
              ? null
              : SafeArea(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                    decoration: BoxDecoration(color: context.colors.surface, border: Border(top: BorderSide(color: context.line))),
                    child: Row(children: [
                      Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('الإجمالي', style: context.text.bodySmall),
                        Text(Fmt.price(unit * _qty), style: context.text.titleLarge),
                      ]),
                      const SizedBox(width: 16),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: p.canOrder ? () => _addToCart(p) : null,
                          icon: const Icon(Icons.add_shopping_cart_rounded),
                          label: Text(p.canOrder ? 'أضف للسلة' : (p.familyIsOpen ? 'غير متوفر' : 'المتجر مغلق')),
                        ),
                      ),
                    ]),
                  ),
                ),
        );
      },
    );
  }
}

/// عنصر تقييم واحد مع رد الأسرة إن وجد
class ReviewTile extends StatelessWidget {
  const ReviewTile({super.key, required this.review, this.trailing});
  final Review review;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            AppAvatar(name: review.customerName ?? 'عميل', size: 30),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(review.customerName ?? 'عميل', style: context.text.titleSmall),
                if (review.productName != null) Text(review.productName!, style: context.text.bodySmall),
              ]),
            ),
            RatingStars(value: review.rating.toDouble()),
          ]),
          if (review.comment?.isNotEmpty ?? false) ...[
            const SizedBox(height: 6),
            Text(review.comment!, style: context.text.bodyMedium),
          ],
          if (review.imageUrl != null) ...[
            const SizedBox(height: 8),
            SizedBox(height: 90, width: 90, child: HerfaImage(url: review.imageUrl, radius: Radii.field)),
          ],
          if (review.familyReply?.isNotEmpty ?? false)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: context.line.withValues(alpha: .4),
                borderRadius: Radii.field,
              ),
              child: Text('رد الأسرة: ${review.familyReply}', style: context.text.bodySmall?.copyWith(color: context.colors.onSurface)),
            ),
          if (trailing != null) trailing!,
          Divider(color: context.line, height: 20),
        ]),
      );
}
