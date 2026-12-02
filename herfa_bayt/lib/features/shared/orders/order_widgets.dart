import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/order_models.dart';

/// بطاقة طلب مختصرة في القوائم (طلباتي، طلبات الأسرة، مراقبة الأدمن)
class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.order, this.showCustomer = false, this.index = 0});
  final Order order;
  final bool showCustomer;
  final int index;

  @override
  Widget build(BuildContext context) {
    final o = order;
    return Card(
      child: InkWell(
        borderRadius: Radii.card,
        onTap: () => context.push('/order/${o.id}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(o.code, style: context.text.titleSmall?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
              const Spacer(),
              StatusPill(label: o.status.label, color: o.status.color, dense: true),
            ]),
            const SizedBox(height: 6),
            Text(
              showCustomer ? o.customerName : (o.familyName ?? ''),
              style: context.text.bodyMedium,
            ),
            const SizedBox(height: 4),
            Text(o.items.map((i) => '${i.productName} × ${i.quantity}').join('، '),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall),
            const SizedBox(height: 10),
            Row(children: [
              Icon(o.deliveryType == DeliveryType.delivery ? Icons.delivery_dining_outlined : Icons.home_work_outlined, size: 16, color: context.muted),
              const SizedBox(width: 4),
              Text(Fmt.ago(o.createdAt), style: context.text.bodySmall),
              if (o.paymentStatusPaid) ...[
                const SizedBox(width: 8),
                const StatusPill(label: 'مدفوع', color: AppColors.success, dense: true),
              ],
              const Spacer(),
              Text(Fmt.price(o.total), style: context.text.titleSmall),
            ]),
          ]),
        ),
      ),
    ).animate(delay: (40 * (index % 10)).ms).fadeIn(duration: 300.ms).slideY(begin: .06);
  }
}

/// الشريط الزمني لحالة الطلب: جديد ← قيد التجهيز ← جاهز ← مكتمل
class OrderTimeline extends StatelessWidget {
  const OrderTimeline({super.key, required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    if (order.status.isClosedNegative) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.error.withValues(alpha: .08), borderRadius: Radii.field),
        child: Row(children: [
          const Icon(Icons.cancel_outlined, color: AppColors.error),
          const SizedBox(width: 10),
          Expanded(
            child: Text('${order.status.label}${order.cancelReason != null ? ': ${order.cancelReason}' : ''}', style: context.text.bodyMedium),
          ),
        ]),
      );
    }
    final current = OrderStatus.flow.indexOf(order.status);
    DateTime? timeOf(OrderStatus s) => order.history.where((h) => h.status == s).map((h) => h.at).firstOrNull;

    return Row(children: [
      for (var i = 0; i < OrderStatus.flow.length; i++) ...[
        Expanded(
          child: Column(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 400),
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i <= current ? AppColors.terracotta : context.colors.surface,
                border: Border.all(color: i <= current ? AppColors.terracotta : context.line, width: 2),
              ),
              child: i < current
                  ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                  : (i == current ? const Icon(Icons.circle, size: 8, color: Colors.white) : null),
            ),
            const SizedBox(height: 6),
            Text(OrderStatus.flow[i].label, style: context.text.labelMedium?.copyWith(fontSize: 11, color: i <= current ? context.colors.onSurface : null)),
            if (timeOf(OrderStatus.flow[i]) != null)
              Text(Fmt.time(timeOf(OrderStatus.flow[i])!), style: context.text.bodySmall?.copyWith(fontSize: 10)),
          ]),
        ),
      ],
    ]);
  }
}
