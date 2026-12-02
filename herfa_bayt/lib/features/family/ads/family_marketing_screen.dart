import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/services/storage_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/models/enums.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/session_controller.dart';

/// أدوات التسويق للأسرة في ثلاثة تبويبات:
///  1) العروض: خصم على منتج لمدة محددة (يظهر في "عروض اليوم")
///  2) الكوبونات: رموز خصم خاصة بالمتجر
///  3) الإعلانات: طلب إعلان مميز في كاروسيل الرئيسية (يمر بموافقة الأدمن)
/// مرتبط بـ: MarketingRepository، جداول offers / coupons / ads.
class FamilyMarketingScreen extends StatelessWidget {
  const FamilyMarketingScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('التسويق'),
            bottom: const TabBar(tabs: [Tab(text: 'العروض'), Tab(text: 'الكوبونات'), Tab(text: 'الإعلانات')]),
          ),
          body: const TabBarView(children: [_OffersTab(), _CouponsTab(), _AdsTab()]),
        ),
      );
}

// ======================================================================
// العروض
// ======================================================================
class _OffersTab extends StatefulWidget {
  const _OffersTab();
  @override
  State<_OffersTab> createState() => _OffersTabState();
}

class _OffersTabState extends State<_OffersTab> {
  late final String _familyId = Provider.of<SessionController>(context, listen: false).myFamily!.id;
  late Future<List<Offer>> _future = Repos.marketing.familyOffers(_familyId);
  void _reload() => setState(() => _future = Repos.marketing.familyOffers(_familyId));

  Future<void> _create() async {
    final products = (await Repos.family.myProducts(_familyId)).where((p) => p.moderationStatus == ModerationStatus.approved).toList();
    if (!mounted) return;
    if (products.isEmpty) {
      Toast.show(context, 'تحتاج منتجًا منشورًا لإنشاء عرض', error: true);
      return;
    }
    String? productId = products.first.id;
    var type = DiscountType.percent;
    final value = TextEditingController();
    final maxQty = TextEditingController();
    var days = 3;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(ctx).bottom + 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('عرض جديد', style: ctx.text.titleLarge),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              value: productId,
              decoration: const InputDecoration(labelText: 'المنتج'),
              items: [for (final p in products) DropdownMenuItem(value: p.id, child: Text(p.name))],
              onChanged: (v) => set(() => productId = v),
            ),
            const SizedBox(height: 12),
            SegmentedButton<DiscountType>(
              segments: [for (final t in DiscountType.values) ButtonSegment(value: t, label: Text(t.label))],
              selected: {type},
              onSelectionChanged: (s) => set(() => type = s.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: value,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: type == DiscountType.percent ? 'نسبة الخصم ٪' : 'مبلغ الخصم'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: maxQty,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'أقصى كمية بالعرض (اختياري)'),
            ),
            const SizedBox(height: 12),
            Text('المدة: $days أيام', style: ctx.text.titleSmall),
            Slider(value: days.toDouble(), min: 1, max: 30, divisions: 29, label: '$days', onChanged: (v) => set(() => days = v.round())),
            FilledButton(onPressed: () => Navigator.pop(ctx, (int.tryParse(value.text) ?? 0) > 0), child: const Text('تفعيل العرض')),
          ]),
        ),
      ),
    );
    if (ok != true || productId == null) return;
    try {
      await Repos.marketing.createOffer(
        productId: productId!,
        familyId: _familyId,
        type: type,
        value: double.parse(value.text),
        endAt: DateTime.now().add(Duration(days: days)),
        maxQty: int.tryParse(maxQty.text),
      );
      _reload();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(onPressed: _create, icon: const Icon(Icons.add_rounded), label: const Text('عرض جديد')),
        body: AsyncView<List<Offer>>(
          future: _future,
          onRetry: _reload,
          isEmpty: (l) => l.isEmpty,
          empty: const EmptyState(icon: Icons.local_offer_outlined, title: 'لا توجد عروض', message: 'العروض تظهر للعملاء في قسم "عروض اليوم"'),
          builder: (list) => ListView.separated(
            padding: Insets.screen.copyWith(top: 12, bottom: 90),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final o = list[i];
              return Card(
                child: ListTile(
                  title: Text(o.productName ?? ''),
                  subtitle: Text('${o.label} • ${o.isLive ? 'ينتهي ${Fmt.date(o.endAt)}' : 'غير ساري'}'
                      '${o.maxQty != null ? ' • بيع ${o.soldQty}/${o.maxQty}' : ''}'),
                  leading: StatusPill(label: o.isLive ? 'ساري' : 'متوقف', color: o.isLive ? AppColors.success : AppColors.inkMuted, dense: true),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) async {
                      v == 'toggle' ? await Repos.marketing.setOfferActive(o.id, !o.isActive) : await Repos.marketing.deleteOffer(o.id);
                      _reload();
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'toggle', child: Text(o.isActive ? 'إيقاف' : 'تفعيل')),
                      const PopupMenuItem(value: 'delete', child: Text('حذف')),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
}

// ======================================================================
// الكوبونات
// ======================================================================
class _CouponsTab extends StatefulWidget {
  const _CouponsTab();
  @override
  State<_CouponsTab> createState() => _CouponsTabState();
}

class _CouponsTabState extends State<_CouponsTab> {
  late final String _familyId = Provider.of<SessionController>(context, listen: false).myFamily!.id;
  late Future<List<Coupon>> _future = Repos.marketing.coupons(familyId: _familyId);
  void _reload() => setState(() => _future = Repos.marketing.coupons(familyId: _familyId));

  Future<void> _create() async {
    final code = await askReason(context, title: 'رمز الكوبون', hint: 'مثال: EID20', required: true);
    if (code == null || !mounted) return;
    final value = await askReason(context, title: 'نسبة الخصم ٪', hint: 'مثال: 15', quick: const ['10', '15', '20']);
    final v = double.tryParse(value ?? '');
    if (v == null || !mounted) return;
    try {
      await Repos.marketing.createCoupon(code: code, familyId: _familyId, type: DiscountType.percent, value: v, usageLimit: 100, expiresAt: DateTime.now().add(const Duration(days: 30)));
      _reload();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(onPressed: _create, icon: const Icon(Icons.add_rounded), label: const Text('كوبون جديد')),
        body: AsyncView<List<Coupon>>(
          future: _future,
          onRetry: _reload,
          isEmpty: (l) => l.isEmpty,
          empty: const EmptyState(icon: Icons.confirmation_number_outlined, title: 'لا توجد كوبونات', message: 'شارك الرمز مع عملائك ليستخدموه عند إتمام الطلب'),
          builder: (list) => ListView.separated(
            padding: Insets.screen.copyWith(top: 12, bottom: 90),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) => CouponTile(
              coupon: list[i],
              onChanged: _reload,
            ),
          ),
        ),
      );
}

/// بطاقة كوبون (تُستخدم عند الأسرة والأدمن)
class CouponTile extends StatelessWidget {
  const CouponTile({super.key, required this.coupon, required this.onChanged});
  final Coupon coupon;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final c = coupon;
    return Card(
      child: ListTile(
        leading: const Icon(Icons.confirmation_number_outlined, color: AppColors.terracotta),
        title: Text(c.code, style: context.text.titleMedium?.copyWith(letterSpacing: 1.5), textDirection: TextDirection.ltr),
        subtitle: Text('${c.discountType == DiscountType.percent ? '${c.value.toStringAsFixed(0)}٪' : Fmt.price(c.value)} • استُخدم ${c.usedCount}${c.usageLimit != null ? '/${c.usageLimit}' : ''}'
            '${c.expiresAt != null ? ' • حتى ${Fmt.date(c.expiresAt!)}' : ''}'),
        trailing: Switch(
          value: c.isActive,
          onChanged: (v) async {
            await Repos.marketing.setCouponActive(c.id, v);
            onChanged();
          },
        ),
        onLongPress: () async {
          if (await confirmAction(context, title: 'حذف الكوبون ${c.code}؟', danger: true, confirm: 'حذف')) {
            await Repos.marketing.deleteCoupon(c.id);
            onChanged();
          }
        },
      ),
    );
  }
}

// ======================================================================
// طلبات الإعلانات المميزة
// ======================================================================
class _AdsTab extends StatefulWidget {
  const _AdsTab();
  @override
  State<_AdsTab> createState() => _AdsTabState();
}

class _AdsTabState extends State<_AdsTab> {
  late final String _familyId = Provider.of<SessionController>(context, listen: false).myFamily!.id;
  late Future<List<AdBanner>> _future = Repos.marketing.allAds(familyId: _familyId);
  void _reload() => setState(() => _future = Repos.marketing.allAds(familyId: _familyId));

  Future<void> _request() async {
    final title = TextEditingController();
    final subtitle = TextEditingController();
    XFile? image;
    var days = 7;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(ctx).bottom + 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('طلب إعلان مميز', style: ctx.text.titleLarge),
            Text('يظهر في بطاقة الإعلانات أعلى الرئيسية بعد موافقة الإدارة', style: ctx.text.bodySmall),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () async {
                final f = await StorageService.pickImage();
                if (f != null) set(() => image = f);
              },
              icon: Icon(image == null ? Icons.add_photo_alternate_outlined : Icons.check_circle_rounded),
              label: Text(image == null ? 'صورة الإعلان (عرضية 16:9)' : 'تم اختيار الصورة'),
            ),
            const SizedBox(height: 12),
            TextField(controller: title, maxLength: 40, decoration: const InputDecoration(labelText: 'العنوان', hintText: 'مثال: كعك العيد وصل')),
            TextField(controller: subtitle, maxLength: 60, decoration: const InputDecoration(labelText: 'نص فرعي')),
            Text('المدة المطلوبة: $days أيام', style: ctx.text.titleSmall),
            Slider(value: days.toDouble(), min: 1, max: 30, divisions: 29, onChanged: (v) => set(() => days = v.round())),
            FilledButton(onPressed: () => Navigator.pop(ctx, title.text.trim().isNotEmpty), child: const Text('إرسال الطلب')),
          ]),
        ),
      ),
    );
    if (ok != true) return;
    try {
      final url = image == null ? null : await StorageService.uploadPublic('ad-images', image!);
      await Repos.marketing.createAd(
        title: title.text.trim(),
        subtitle: subtitle.text.trim(),
        imageUrl: url,
        type: AdType.family,
        targetId: _familyId,
        startAt: DateTime.now(),
        endAt: DateTime.now().add(Duration(days: days)),
      );
      _reload();
      if (mounted) Toast.show(context, 'أُرسل طلب الإعلان للإدارة');
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(onPressed: _request, icon: const Icon(Icons.campaign_outlined), label: const Text('طلب إعلان')),
        body: AsyncView<List<AdBanner>>(
          future: _future,
          onRetry: _reload,
          isEmpty: (l) => l.isEmpty,
          empty: const EmptyState(icon: Icons.campaign_outlined, title: 'لا توجد إعلانات', message: 'اطلب إعلانًا مميزًا ليظهر متجرك في أعلى الصفحة الرئيسية'),
          builder: (list) => ListView.separated(
            padding: Insets.screen.copyWith(top: 12, bottom: 90),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final a = list[i];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    SizedBox(width: 96, height: 54, child: HerfaImage(url: a.imageUrl, radius: Radii.field)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(a.title, style: context.text.titleSmall),
                        Text('${Fmt.date(a.startAt)} ← ${Fmt.date(a.endAt)}', style: context.text.bodySmall),
                        if (a.status == ModerationStatus.approved)
                          Text('${Fmt.number(a.views)} مشاهدة • ${Fmt.number(a.clicks)} نقرة', style: context.text.bodySmall),
                        if (a.rejectionReason != null) Text(a.rejectionReason!, style: context.text.bodySmall?.copyWith(color: AppColors.error)),
                      ]),
                    ),
                    StatusPill(label: a.status.label, color: a.status.color, dense: true),
                  ]),
                ),
              );
            },
          ),
        ),
      );
}
