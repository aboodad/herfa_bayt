import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/json_utils.dart';
import '../../../data/repositories/repos.dart';

/// لوحة الإحصائيات: مؤشرات المنصة، ما ينتظر قرار الأدمن، مخطط الطلبات لـ 14 يومًا،
/// توزيع حالات الطلبات، وأكثر التصنيفات طلبًا.
/// مرتبط بـ: الدالة admin_dashboard_stats.
class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key, required this.onOpen});
  final void Function(int section) onOpen;

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  late Future<Json> _future = Repos.admin.dashboardStats();
  void _reload() => setState(() => _future = Repos.admin.dashboardStats());

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: () async => _reload(),
        child: AsyncView<Json>(
          future: _future,
          onRetry: _reload,
          builder: (s) {
            final wide = MediaQuery.sizeOf(context).width >= 900;
            final days = asJsonList(s['orders_by_day']);
            final byStatus = asJson(s['orders_by_status']) ?? {};
            final cats = asJsonList(s['top_categories']);

            return ListView(padding: const EdgeInsets.all(20), children: [
              // يحتاج قرارك
              Text('بانتظار قرارك', style: context.text.titleMedium),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: wide ? 5 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.5,
                children: [
                  KpiTile(label: 'منتجات للمراجعة', value: Fmt.number(asInt(s['pending_products'])), icon: Icons.fact_check_outlined, highlight: asInt(s['pending_products']) > 0, onTap: () => widget.onOpen(1)),
                  KpiTile(label: 'أسر للاعتماد', value: Fmt.number(asInt(s['pending_families'])), icon: Icons.storefront_outlined, color: AppColors.indigo, highlight: asInt(s['pending_families']) > 0, onTap: () => widget.onOpen(2)),
                  KpiTile(label: 'طلبات إعلان', value: Fmt.number(asInt(s['pending_ads'])), icon: Icons.campaign_outlined, color: AppColors.saffron, onTap: () => widget.onOpen(5)),
                  KpiTile(label: 'بلاغات مفتوحة', value: Fmt.number(asInt(s['open_reports'])), icon: Icons.flag_outlined, color: AppColors.error, onTap: () => widget.onOpen(7)),
                  KpiTile(label: 'تذاكر دعم', value: Fmt.number(asInt(s['open_tickets'])), icon: Icons.support_agent_outlined, color: AppColors.info, onTap: () => widget.onOpen(8)),
                ].animate(interval: 50.ms).fadeIn().scaleXY(begin: .96),
              ),
              const SizedBox(height: 24),
              Text('المنصة', style: context.text.titleMedium),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: wide ? 5 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.5,
                children: [
                  KpiTile(label: 'العملاء', value: Fmt.number(asInt(s['customers'])), icon: Icons.people_outline_rounded, color: AppColors.indigo),
                  KpiTile(label: 'أسر معتمدة', value: Fmt.number(asInt(s['families'])), icon: Icons.storefront_rounded, color: AppColors.clay),
                  KpiTile(label: 'منتجات منشورة', value: Fmt.number(asInt(s['products'])), icon: Icons.inventory_2_outlined, color: AppColors.sage),
                  KpiTile(label: 'طلبات اليوم / الكل', value: '${Fmt.number(asInt(s['orders_today']))} / ${Fmt.number(asInt(s['orders_total']))}', icon: Icons.receipt_long_outlined, onTap: () => widget.onOpen(3)),
                  KpiTile(label: 'قيمة الطلبات المكتملة', value: Fmt.price(asDouble(s['revenue'])), icon: Icons.payments_outlined, color: AppColors.success),
                ],
              ),
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('الطلبات — آخر ١٤ يومًا', style: context.text.titleMedium),
                    const SizedBox(height: 14),
                    BarsChart(
                      values: days.map((d) => asDouble(d['count'])).toList(),
                      labels: days.map((d) => DateTime.parse(d['day']).day.toString()).toList(),
                      height: 140,
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              Flex(
                direction: wide ? Axis.horizontal : Axis.vertical,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _wrap(wide, Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('توزيع حالات الطلبات', style: context.text.titleMedium),
                        const SizedBox(height: 12),
                        _StatusBar(counts: {for (final st in OrderStatus.values) st: asInt(byStatus[st.db])}),
                      ]),
                    ),
                  )),
                  SizedBox(width: wide ? 16 : 0, height: wide ? 0 : 16),
                  _wrap(wide, Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('أكثر التصنيفات طلبًا', style: context.text.titleMedium),
                        const SizedBox(height: 12),
                        if (cats.isEmpty) Text('لا توجد بيانات بعد', style: context.text.bodySmall),
                        for (final c in cats) _CategoryBar(name: c['name'], qty: asInt(c['qty']), max: asInt(cats.first['qty']), color: AppColors.fromHex(c['color_hex'])),
                      ]),
                    ),
                  )),
                ],
              ),
            ]);
          },
        ),
      );

  Widget _wrap(bool wide, Widget child) => wide ? Expanded(child: child) : child;
}

/// شريط أفقي مقسم بنسب حالات الطلبات + مفتاح الألوان
class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.counts});
  final Map<OrderStatus, int> counts;

  @override
  Widget build(BuildContext context) {
    final total = counts.values.fold(0, (a, b) => a + b);
    if (total == 0) return Text('لا توجد طلبات بعد', style: context.text.bodySmall);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
        borderRadius: Radii.pill,
        child: SizedBox(
          height: 14,
          child: Row(children: [
            for (final e in counts.entries)
              if (e.value > 0) Expanded(flex: e.value, child: Container(color: e.key.color)),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Wrap(spacing: 14, runSpacing: 6, children: [
        for (final e in counts.entries)
          if (e.value > 0)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: e.key.color, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Text('${e.key.label} ${Fmt.number(e.value)}', style: context.text.bodySmall),
            ]),
      ]),
    ]);
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({required this.name, required this.qty, required this.max, required this.color});
  final String name;
  final int qty;
  final int max;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          SizedBox(width: 110, child: Text(name, style: context.text.bodySmall, overflow: TextOverflow.ellipsis)),
          Expanded(
            child: ClipRRect(
              borderRadius: Radii.pill,
              child: LinearProgressIndicator(value: max == 0 ? 0 : qty / max, minHeight: 10, color: color, backgroundColor: context.line),
            ),
          ),
          const SizedBox(width: 8),
          Text(Fmt.number(qty), style: context.text.bodySmall),
        ]),
      );
}
