import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/services/storage_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/models/enums.dart';
import '../../../data/repositories/repos.dart';
import '../../family/ads/family_marketing_screen.dart' show CouponTile;

/// إدارة بطاقات الإعلانات في الرئيسية + الكوبونات العامة.
///  - إنشاء بنر من الإدارة (ينشر مباشرة) بنوع الوجهة: عروض / تصنيف / أسرة / منتج / رابط
///  - مراجعة طلبات الأسر (اعتماد مع تحديد المدة والترتيب، أو رفض مع سبب)
///  - إحصائيات المشاهدات والنقرات ونسبة النقر لكل إعلان
/// مرتبط بـ: MarketingRepository، الدالة moderate_ad، جدول ads.
class AdminAdsScreen extends StatelessWidget {
  const AdminAdsScreen({super.key});

  @override
  Widget build(BuildContext context) => const DefaultTabController(
        length: 2,
        child: Column(children: [
          TabBar(tabs: [Tab(text: 'الإعلانات'), Tab(text: 'كوبونات عامة')]),
          Expanded(child: TabBarView(children: [_AdsList(), _GlobalCoupons()])),
        ]),
      );
}

class _AdsList extends StatefulWidget {
  const _AdsList();
  @override
  State<_AdsList> createState() => _AdsListState();
}

class _AdsListState extends State<_AdsList> {
  late Future<List<AdBanner>> _future = Repos.marketing.allAds();
  void _reload() => setState(() => _future = Repos.marketing.allAds());

  Future<void> _create() async {
    final title = TextEditingController();
    final subtitle = TextEditingController();
    final badge = TextEditingController();
    final target = TextEditingController();
    var type = AdType.offers;
    var days = 7;
    var countdown = false;
    XFile? image;
    final cats = await Repos.catalog.categories();
    if (!mounted) return;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(ctx).bottom + 20),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('إعلان جديد', style: ctx.text.titleLarge),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final f = await StorageService.pickImage();
                  if (f != null) set(() => image = f);
                },
                icon: Icon(image == null ? Icons.add_photo_alternate_outlined : Icons.check_circle_rounded),
                label: Text(image == null ? 'صورة (اختياري — بدونها يظهر تصميم بلون الهوية)' : 'تم اختيار الصورة'),
              ),
              const SizedBox(height: 10),
              TextField(controller: title, decoration: const InputDecoration(labelText: 'العنوان')),
              const SizedBox(height: 10),
              TextField(controller: subtitle, decoration: const InputDecoration(labelText: 'النص الفرعي')),
              const SizedBox(height: 10),
              TextField(controller: badge, decoration: const InputDecoration(labelText: 'الشارة', hintText: 'خصم ٢٠٪ / جديد')),
              const SizedBox(height: 12),
              Text('عند الضغط يفتح:', style: ctx.text.titleSmall),
              Wrap(spacing: 8, children: [
                for (final t in AdType.values) ChoiceChip(label: Text(t.label), selected: type == t, onSelected: (_) => set(() => type = t)),
              ]),
              const SizedBox(height: 8),
              if (type == AdType.category)
                DropdownButtonFormField<String>(
                  decoration: const InputDecoration(labelText: 'التصنيف'),
                  items: [for (final c in cats) DropdownMenuItem(value: '${c.id}', child: Text(c.name))],
                  onChanged: (v) => target.text = v ?? '',
                )
              else if (type != AdType.offers)
                TextField(
                  controller: target,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(labelText: type == AdType.url ? 'الرابط https://' : 'معرّف ${type.label} (UUID)'),
                ),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('إظهار عداد تنازلي'), value: countdown, onChanged: (v) => set(() => countdown = v)),
              Text('المدة: $days أيام', style: ctx.text.titleSmall),
              Slider(value: days.toDouble(), min: 1, max: 60, divisions: 59, onChanged: (v) => set(() => days = v.round())),
              FilledButton(onPressed: () => Navigator.pop(ctx, title.text.trim().isNotEmpty), child: const Text('نشر الإعلان')),
            ]),
          ),
        ),
      ),
    );
    if (ok != true) return;
    try {
      final url = image == null ? null : await StorageService.uploadPublic('ad-images', image!);
      await Repos.marketing.createAd(
        title: title.text.trim(),
        subtitle: subtitle.text.trim().isEmpty ? null : subtitle.text.trim(),
        badgeText: badge.text.trim().isEmpty ? null : badge.text.trim(),
        imageUrl: url,
        type: type,
        targetId: type == AdType.url || target.text.trim().isEmpty ? null : target.text.trim(),
        url: type == AdType.url ? target.text.trim() : null,
        startAt: DateTime.now(),
        endAt: DateTime.now().add(Duration(days: days)),
        showCountdown: countdown,
        publishNow: true,
      );
      _reload();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  Future<void> _moderate(AdBanner a, bool approve) async {
    String? reason;
    if (!approve) {
      reason = await askReason(context, title: 'سبب رفض الإعلان', quick: const ['الصورة غير مناسبة', 'لا توجد مساحة إعلانية في هذه الفترة', 'المحتوى مخالف']);
      if (reason == null) return;
    }
    try {
      await Repos.marketing.moderateAd(a.id, approve, reason: reason, start: approve ? DateTime.now() : null);
      _reload();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(onPressed: _create, icon: const Icon(Icons.add_rounded), label: const Text('إعلان جديد')),
        body: RefreshIndicator(
          onRefresh: () async => _reload(),
          child: AsyncView<List<AdBanner>>(
            future: _future,
            onRetry: _reload,
            isEmpty: (l) => l.isEmpty,
            empty: const EmptyState(icon: Icons.campaign_outlined, title: 'لا توجد إعلانات'),
            builder: (list) {
              // طلبات الأسر المعلقة أولًا
              list.sort((a, b) => (a.status == ModerationStatus.pendingReview ? 0 : 1).compareTo(b.status == ModerationStatus.pendingReview ? 0 : 1));
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (_, i) {
                  final a = list[i];
                  final ctr = a.views == 0 ? 0 : a.clicks / a.views * 100;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          SizedBox(width: 112, height: 63, child: HerfaImage(url: a.imageUrl, radius: Radii.field)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(a.title, style: context.text.titleSmall),
                              Text(a.ownerFamilyName != null ? 'طلب من: ${a.ownerFamilyName}' : 'من الإدارة • ${a.adType.label}', style: context.text.bodySmall),
                              Text('${Fmt.date(a.startAt)} ← ${Fmt.date(a.endAt)}', style: context.text.bodySmall),
                            ]),
                          ),
                          StatusPill(label: a.isLive ? 'معروض الآن' : a.status.label, color: a.isLive ? AppColors.success : a.status.color, dense: true),
                        ]),
                        const SizedBox(height: 8),
                        Row(children: [
                          Text('👁 ${Fmt.number(a.views)}   •   نقرات ${Fmt.number(a.clicks)}   •   نسبة النقر ${ctr.toStringAsFixed(1)}٪', style: context.text.bodySmall),
                          const Spacer(),
                          if (a.status != ModerationStatus.pendingReview)
                            IconButton(
                              tooltip: 'حذف',
                              onPressed: () async {
                                if (await confirmAction(context, title: 'حذف الإعلان؟', danger: true, confirm: 'حذف')) {
                                  await Repos.marketing.deleteAd(a.id);
                                  _reload();
                                }
                              },
                              icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                            ),
                        ]),
                        if (a.status == ModerationStatus.pendingReview)
                          Row(children: [
                            Expanded(child: BusyButton(label: 'موافقة ونشر', color: AppColors.success, onPressed: () => _moderate(a, true))),
                            const SizedBox(width: 10),
                            Expanded(child: BusyButton(label: 'رفض', outlined: true, onPressed: () => _moderate(a, false))),
                          ]),
                      ]),
                    ),
                  );
                },
              );
            },
          ),
        ),
      );
}

class _GlobalCoupons extends StatefulWidget {
  const _GlobalCoupons();
  @override
  State<_GlobalCoupons> createState() => _GlobalCouponsState();
}

class _GlobalCouponsState extends State<_GlobalCoupons> {
  late Future<List<Coupon>> _future = Repos.marketing.coupons();
  void _reload() => setState(() => _future = Repos.marketing.coupons());

  Future<void> _create() async {
    final code = await askReason(context, title: 'رمز الكوبون العام', hint: 'مثال: HERFA10');
    if (code == null || !mounted) return;
    final v = double.tryParse(await askReason(context, title: 'نسبة الخصم ٪', quick: const ['5', '10', '15']) ?? '');
    if (v == null || !mounted) return;
    final min = double.tryParse(await askReason(context, title: 'الحد الأدنى للطلب', hint: '0', required: false) ?? '') ?? 0;
    try {
      await Repos.marketing.createCoupon(code: code, type: DiscountType.percent, value: v, minOrder: min, usageLimit: 500);
      _reload();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(onPressed: _create, icon: const Icon(Icons.add_rounded), label: const Text('كوبون عام')),
        body: AsyncView<List<Coupon>>(
          future: _future,
          onRetry: _reload,
          isEmpty: (l) => l.isEmpty,
          empty: const EmptyState(icon: Icons.confirmation_number_outlined, title: 'لا توجد كوبونات عامة', message: 'الكوبون العام يعمل مع كل الأسر'),
          builder: (list) => ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) => CouponTile(coupon: list[i], onChanged: _reload),
          ),
        ),
      );
}
