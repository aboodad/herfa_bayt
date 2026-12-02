import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/herfa_motifs.dart';
import '../../../data/models/json_utils.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/session_controller.dart';
import '../../shared/widgets/header_actions.dart';

/// ملخص المتجر للأسرة: مؤشرات اليوم، مخطط طلبات آخر 7 أيام، الأكثر طلبًا، وتنبيهات.
/// مرتبط بـ: الدالة family_dashboard_stats في الخادم.
class FamilyDashboardTab extends StatefulWidget {
  const FamilyDashboardTab({super.key, required this.onOpenTab});
  final ValueChanged<int> onOpenTab;

  @override
  State<FamilyDashboardTab> createState() => _FamilyDashboardTabState();
}

class _FamilyDashboardTabState extends State<FamilyDashboardTab> {
  late Future<Json> _future = Repos.family.dashboardStats();
  void _reload() => setState(() => _future = Repos.family.dashboardStats());

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final fam = session.myFamily;
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          AppAvatar(url: fam?.avatarUrl, name: fam?.storeName ?? '', size: 34),
          const SizedBox(width: 10),
          Expanded(child: Text(fam?.storeName ?? '', overflow: TextOverflow.ellipsis)),
        ]),
        actions: const [NotificationBell()],
      ),
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: AsyncView<Json>(
          future: _future,
          onRetry: _reload,
          builder: (s) {
            final days = asJsonList(s['orders_by_day']);
            final top = asJsonList(s['top_products']);
            return ListView(padding: Insets.screen.copyWith(bottom: 32), children: [
              // حالة المتجر
              if (fam != null && !fam.isOpen)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppColors.error.withValues(alpha: .08), borderRadius: Radii.field),
                  child: Row(children: [
                    const Icon(Icons.storefront_outlined, color: AppColors.error),
                    const SizedBox(width: 8),
                    const Expanded(child: Text('متجرك مغلق ولا يستقبل طلبات')),
                    TextButton(onPressed: () => widget.onOpenTab(4), child: const Text('فتح')),
                  ]),
                ),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.45,
                children: [
                  KpiTile(label: 'طلبات جديدة', value: Fmt.number(asInt(s['new_orders'])), icon: Icons.fiber_new_rounded, highlight: asInt(s['new_orders']) > 0, onTap: () => widget.onOpenTab(1)),
                  KpiTile(label: 'قيد التجهيز / جاهزة', value: Fmt.number(asInt(s['preparing'])), icon: Icons.soup_kitchen_outlined, color: AppColors.warning, onTap: () => widget.onOpenTab(1)),
                  KpiTile(label: 'مبيعات هذا الشهر', value: Fmt.price(asDouble(s['revenue_month'])), icon: Icons.payments_outlined, color: AppColors.success),
                  KpiTile(
                    label: 'التقييم (${Fmt.number(asInt(s['rating_count']))})',
                    value: asDouble(s['rating_avg']) == 0 ? '—' : asDouble(s['rating_avg']).toStringAsFixed(1),
                    icon: Icons.star_outline_rounded,
                    color: AppColors.saffron,
                  ),
                ].animate(interval: 60.ms).fadeIn().slideY(begin: .1),
              ),
              const SizedBox(height: 22),
              Text('طلبات آخر ٧ أيام', style: context.text.titleMedium),
              const SizedBox(height: 12),
              BarsChart(
                values: days.map((d) => asDouble(d['count'])).toList(),
                labels: days.map((d) => Fmt.dayShort(DateTime.parse(d['day']))).toList(),
                height: 120,
              ),
              // تنبيهات تحتاج إجراء
              const SizedBox(height: 18),
              if (asInt(s['pending_products']) > 0)
                _Alert(icon: Icons.hourglass_top_rounded, color: AppColors.warning, text: '${Fmt.number(asInt(s['pending_products']))} منتج بانتظار مراجعة الإدارة', onTap: () => widget.onOpenTab(2)),
              if (asInt(s['rejected_products']) > 0)
                _Alert(icon: Icons.error_outline_rounded, color: AppColors.error, text: '${Fmt.number(asInt(s['rejected_products']))} منتج مرفوض يحتاج تعديل', onTap: () => widget.onOpenTab(2)),
              if (asInt(s['unpaid_completed']) > 0)
                _Alert(icon: Icons.payments_outlined, color: AppColors.info, text: '${Fmt.number(asInt(s['unpaid_completed']))} طلب مكتمل لم يُؤكد دفعه', onTap: () => widget.onOpenTab(1)),
              const SizedBox(height: 10),
              if (top.isNotEmpty) ...[
                Text('الأكثر طلبًا', style: context.text.titleMedium),
                const SizedBox(height: 8),
                for (final (i, t) in top.indexed)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Text('${i + 1}'.padLeft(2, '0'), style: context.text.titleMedium?.copyWith(color: AppColors.terracotta)),
                    title: Text(t['name'] ?? ''),
                    trailing: Text('${Fmt.number(asInt(t['qty']))} قطعة', style: context.text.bodySmall),
                  ),
              ],
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: KpiTile(label: 'متابعون', value: Fmt.number(asInt(s['followers'])), icon: Icons.people_outline_rounded, color: AppColors.indigo)),
                const SizedBox(width: 12),
                Expanded(child: KpiTile(label: 'منتجات منشورة', value: Fmt.number(asInt(s['products'])), icon: Icons.inventory_2_outlined, color: AppColors.clay)),
              ]),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => context.push('/family/product-form'),
                icon: const Icon(Icons.add_rounded),
                label: const Text('إضافة منتج جديد'),
              ),
              const SizedBox(height: 24),
              const SaduBand(height: 12, opacity: .5),
            ]);
          },
        ),
      ),
    );
  }
}

class _Alert extends StatelessWidget {
  const _Alert({required this.icon, required this.color, required this.text, required this.onTap});
  final IconData icon;
  final Color color;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: color.withValues(alpha: .08),
          borderRadius: Radii.field,
          child: InkWell(
            borderRadius: Radii.field,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(text, style: context.text.bodyMedium)),
                Icon(Icons.chevron_left_rounded, color: context.muted),
              ]),
            ),
          ),
        ),
      );
}
