import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/session_controller.dart';
import '../../customer/catalog/product_details_screen.dart' show ReviewTile;

/// إعدادات المتجر للأسرة: فتح/إغلاق، أوقات العمل، التوصيل والاستلام، التسويق، التقييمات والرد عليها.
/// التعديلات التشغيلية هنا لا تحتاج مراجعة؛ تعديل الهوية يمر بصفحة "تعديل البيانات".
/// مرتبط بـ: FamilyRepository.updateStore، التقييمات (reply_review).
class StoreTab extends StatelessWidget {
  const StoreTab({super.key});

  Future<void> _update(BuildContext context, Map<String, dynamic> values) async {
    final s = Provider.of<SessionController>(context, listen: false);
    try {
      await Repos.family.updateStore(s.myFamily!.id, values);
      await s.refresh();
    } catch (e) {
      if (context.mounted) Toast.error(context, e);
    }
  }

  Future<void> _editHours(BuildContext context, Family f) async {
    TimeOfDay parse(String v) => TimeOfDay(hour: int.parse(v.split(':')[0]), minute: int.parse(v.split(':')[1]));
    String fmt(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    final from = await showTimePicker(context: context, initialTime: parse(f.workingFrom), helpText: 'يبدأ العمل');
    if (from == null || !context.mounted) return;
    final to = await showTimePicker(context: context, initialTime: parse(f.workingTo), helpText: 'ينتهي العمل');
    if (to == null || !context.mounted) return;
    await _update(context, {'working_hours': {'from': fmt(from), 'to': fmt(to), 'days_off': []}});
  }

  Future<void> _editFee(BuildContext context, Family f) async {
    final v = await askReason(context, title: 'رسوم التوصيل (ر.ي)', hint: '0 = مجاني', required: true);
    final fee = double.tryParse(v ?? '');
    if (fee != null && context.mounted) await _update(context, {'delivery_fee': fee});
  }

  @override
  Widget build(BuildContext context) {
    final f = context.watch<SessionController>().myFamily;
    if (f == null) return const Scaffold(body: AppLoader());
    return Scaffold(
      appBar: AppBar(title: const Text('المتجر'), actions: [IconButton(onPressed: () => context.push('/settings'), icon: const Icon(Icons.settings_outlined))]),
      body: ListView(padding: Insets.screen.copyWith(bottom: 32), children: [
        // مفتاح فتح/إغلاق كبير وواضح
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: (f.isOpen ? AppColors.success : AppColors.error).withValues(alpha: .08),
            borderRadius: Radii.card,
            border: Border.all(color: (f.isOpen ? AppColors.success : AppColors.error).withValues(alpha: .3)),
          ),
          child: Row(children: [
            Icon(f.isOpen ? Icons.storefront_rounded : Icons.store_mall_directory_outlined, color: f.isOpen ? AppColors.success : AppColors.error, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(f.isOpen ? 'المتجر مفتوح' : 'المتجر مغلق', style: context.text.titleMedium),
                Text(f.isOpen ? 'يستقبل طلبات جديدة' : 'لا تصل طلبات جديدة حتى تفتحه', style: context.text.bodySmall),
              ]),
            ),
            Switch(value: f.isOpen, activeColor: AppColors.success, onChanged: (v) => _update(context, {'is_open': v})),
          ]),
        ),
        const SizedBox(height: 12),
        _Row(icon: Icons.schedule_rounded, title: 'أوقات العمل', value: '${f.workingFrom} — ${f.workingTo}', onTap: () => _editHours(context, f)),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.delivery_dining_outlined, color: AppColors.terracotta),
          title: const Text('أوفر التوصيل'),
          value: f.offersDelivery,
          onChanged: (v) => _update(context, {'offers_delivery': v}),
        ),
        if (f.offersDelivery)
          _Row(icon: Icons.payments_outlined, title: 'رسوم التوصيل', value: f.deliveryFee == 0 ? 'مجاني' : f.deliveryFee.toStringAsFixed(0), onTap: () => _editFee(context, f)),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.home_work_outlined, color: AppColors.terracotta),
          title: const Text('أسمح بالاستلام من المنزل'),
          value: f.offersPickup,
          onChanged: (v) => _update(context, {'offers_pickup': v}),
        ),
        Divider(color: context.line, height: 24),
        _Row(icon: Icons.edit_outlined, title: 'تعديل بيانات المتجر', value: 'الاسم، الشعار، الواتساب، الحكاية', onTap: () => context.push('/store-setup')),
        _Row(icon: Icons.campaign_outlined, title: 'العروض والكوبونات والإعلانات', value: 'زد مبيعاتك', onTap: () => context.push('/family/marketing')),
        _Row(icon: Icons.visibility_outlined, title: 'معاينة متجري كما يراه العميل', value: '', onTap: () => context.push('/family-store/${f.id}')),
        Divider(color: context.line, height: 24),
        Text('تقييمات العملاء', style: context.text.titleMedium),
        const SizedBox(height: 8),
        _ReviewsSection(familyId: f.id),
      ]),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, required this.value, required this.onTap});
  final IconData icon;
  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon, color: AppColors.terracotta),
        title: Text(title),
        subtitle: value.isEmpty ? null : Text(value),
        trailing: Icon(Icons.chevron_left_rounded, color: context.muted),
        onTap: onTap,
      );
}

/// تقييمات المتجر مع زر الرد لكل تقييم
class _ReviewsSection extends StatefulWidget {
  const _ReviewsSection({required this.familyId});
  final String familyId;

  @override
  State<_ReviewsSection> createState() => _ReviewsSectionState();
}

class _ReviewsSectionState extends State<_ReviewsSection> {
  late Future<List<Review>> _future = Repos.catalog.familyReviews(widget.familyId);

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Review>>(
        future: _future,
        builder: (_, s) {
          final list = s.data ?? const <Review>[];
          if (list.isEmpty) return Text('لا توجد تقييمات بعد', style: context.text.bodySmall);
          return Column(children: [
            for (final r in list)
              ReviewTile(
                review: r,
                trailing: r.familyReply == null
                    ? TextButton.icon(
                        onPressed: () async {
                          final reply = await askReason(context, title: 'ردك على التقييم', hint: 'شكرًا لتقييمك…');
                          if (reply == null) return;
                          try {
                            await Repos.orders.replyToReview(r.id, reply);
                            setState(() => _future = Repos.catalog.familyReviews(widget.familyId));
                          } catch (e) {
                            if (context.mounted) Toast.error(context, e);
                          }
                        },
                        icon: const Icon(Icons.reply_rounded, size: 18),
                        label: const Text('رد'),
                      )
                    : null,
              ),
          ]);
        },
      );
}
