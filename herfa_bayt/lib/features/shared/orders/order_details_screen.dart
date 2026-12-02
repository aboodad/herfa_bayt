import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/services/whatsapp_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/order_models.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/session_controller.dart';
import '../report_sheet.dart';
import 'order_widgets.dart';

/// تفاصيل الطلب — شاشة واحدة لكل الأدوار، والأزرار تختلف حسب الدور:
///  - العميل: إلغاء (ما دام جديدًا)، إعادة الإرسال لواتساب، مراسلة الأسرة، التقييم بعد الاكتمال
///  - الأسرة: قبول/رفض، جاهز، تم التسليم، تأكيد استلام الدفع، التواصل مع العميل
///  - الأدمن: إلغاء أو إكمال الطلب في حالات النزاع
/// الحالة تتحدث لحظيًا عبر Realtime (عند تغيير الأسرة للحالة يراها العميل فورًا).
/// مرتبط بـ: OrderRepository (updateStatus, confirmPayment)، update_order_status في الخادم.
class OrderDetailsScreen extends StatefulWidget {
  const OrderDetailsScreen({super.key, required this.orderId});
  final String orderId;

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  Order? _order;
  Object? _error;
  StreamSubscription? _live;

  @override
  void initState() {
    super.initState();
    _load();
    // أي تغيير على صف الطلب ← إعادة تحميل التفاصيل
    _live = Repos.orders.orderStream(widget.orderId).skip(1).listen((_) => _load());
  }

  Future<void> _load() async {
    try {
      final o = await Repos.orders.orderById(widget.orderId);
      if (mounted) setState(() => _order = o);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  void dispose() {
    _live?.cancel();
    super.dispose();
  }

  Future<void> _setStatus(OrderStatus status, {bool askWhy = false}) async {
    String? reason;
    if (askWhy) {
      reason = await askReason(
        context,
        title: status == OrderStatus.rejected ? 'سبب الاعتذار عن الطلب' : 'سبب الإلغاء',
        quick: const ['المنتج غير متوفر حاليًا', 'لا نوصل لهذه المنطقة', 'الموعد غير مناسب', 'لم يتم الدفع'],
        required: Provider.of<SessionController>(context, listen: false).role != UserRole.customer,
      );
      if (reason == null) return;
    }
    try {
      await Repos.orders.updateStatus(widget.orderId, status, reason: reason);
      await _load();
      if (mounted) Toast.show(context, 'تم تحديث الطلب: ${status.label}');
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  Future<void> _resendWhatsapp(Order o) async {
    final ok = await WhatsAppService.open(o.familyWhatsapp ?? '', WhatsAppService.followUpMessage(o));
    if (ok) Repos.orders.markWhatsappOpened(o.id).ignore();
  }

  Future<void> _chat(Order o, UserRole role) async {
    try {
      final id = role == UserRole.customer
          ? await Repos.chat.start(type: ConversationType.customerFamily, familyId: o.familyId, orderId: o.id)
          : await Repos.chat.start(type: ConversationType.familyAdmin, orderId: o.id, subject: 'بخصوص الطلب ${o.code}');
      if (mounted) context.push('/chat/$id');
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = context.select<SessionController, UserRole?>((s) => s.role) ?? UserRole.customer;
    final o = _order;
    if (o == null) {
      return Scaffold(
        appBar: AppBar(),
        body: _error != null ? EmptyState(title: 'تعذر تحميل الطلب', actionLabel: 'إعادة المحاولة', onAction: _load) : const AppLoader(),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(o.code),
        actions: [
          IconButton(
            tooltip: 'نسخ رقم الطلب',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: o.code));
              Toast.show(context, 'تم نسخ رقم الطلب');
            },
            icon: const Icon(Icons.copy_rounded),
          ),
          PopupMenuButton<String>(
            onSelected: (_) => showReportSheet(context, target: ReportTarget.order, targetId: o.id),
            itemBuilder: (_) => const [PopupMenuItem(value: 'r', child: Text('الإبلاغ عن مشكلة'))],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: Insets.screen.copyWith(top: 8, bottom: 32), children: [
          Row(children: [
            StatusPill(label: o.status.label, color: o.status.color),
            const SizedBox(width: 8),
            StatusPill(label: o.paymentStatusPaid ? 'مدفوع' : 'بانتظار الدفع', color: o.paymentStatusPaid ? AppColors.success : AppColors.inkMuted),
            const Spacer(),
            Text(Fmt.dateTime(o.createdAt), style: context.text.bodySmall),
          ]),
          const SizedBox(height: 22),
          OrderTimeline(order: o),

          // تنبيه للعميل إن لم يرسل الطلب لواتساب بعد
          if (role == UserRole.customer && !o.whatsappOpened && o.status == OrderStatus.newOrder) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.warning.withValues(alpha: .12), borderRadius: Radii.field),
              child: Text('لم يُرسل الطلب عبر واتساب بعد. سيُلغى تلقائيًا إن لم يُرسل خلال ٢٤ ساعة.', style: context.text.bodySmall),
            ),
          ],

          // ---------- الأصناف ----------
          const SizedBox(height: 22),
          Text('الأصناف', style: context.text.titleMedium),
          const SizedBox(height: 8),
          for (final i in o.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${Fmt.number(i.quantity)}×', style: context.text.titleSmall?.copyWith(color: AppColors.terracotta)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(i.productName + (i.variantName != null ? ' (${i.variantName})' : ''), style: context.text.bodyMedium),
                    if (i.notes?.isNotEmpty ?? false) Text('ملاحظة: ${i.notes}', style: context.text.bodySmall),
                    if (role == UserRole.customer && o.status == OrderStatus.completed && i.productId != null)
                      o.reviewedProductIds.contains(i.productId)
                          ? Text('✓ تم التقييم', style: context.text.bodySmall?.copyWith(color: AppColors.success))
                          : TextButton(
                              style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero),
                              onPressed: () => context.push('/review/${o.id}').then((_) => _load()),
                              child: const Text('قيّم المنتج'),
                            ),
                  ]),
                ),
                Text(Fmt.price(i.lineTotal), style: context.text.bodyMedium),
              ]),
            ),
          Divider(color: context.line, height: 24),
          _Line('المجموع', Fmt.price(o.subtotal)),
          if (o.discount > 0) _Line('الخصم${o.couponCode != null ? ' (${o.couponCode})' : ''}', '− ${Fmt.price(o.discount)}'),
          _Line('التوصيل', o.deliveryFee == 0 ? 'مجاني' : Fmt.price(o.deliveryFee)),
          _Line('الإجمالي', Fmt.price(o.total), bold: true),

          // ---------- الاستلام والتواصل ----------
          const SizedBox(height: 22),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _Info(Icons.storefront_outlined, 'الأسرة', o.familyName ?? '—'),
                _Info(Icons.person_outline_rounded, 'العميل', '${o.customerName} • ${o.customerPhone}'),
                _Info(o.deliveryType == DeliveryType.delivery ? Icons.delivery_dining_outlined : Icons.home_work_outlined, 'الاستلام', o.deliveryType.label),
                if (o.address != null) _Info(Icons.place_outlined, 'العنوان', o.address!),
                if (o.scheduledAt != null) _Info(Icons.event_outlined, 'الموعد', Fmt.dateTime(o.scheduledAt!)),
                _Info(Icons.payments_outlined, 'الدفع', o.paymentMethod.label),
                if (o.notes?.isNotEmpty ?? false) _Info(Icons.notes_rounded, 'ملاحظات', o.notes!),
              ]),
            ),
          ),
          const SizedBox(height: 22),
          ..._actions(o, role),
        ]),
      ),
    );
  }

  /// الأزرار حسب الدور والحالة الحالية
  List<Widget> _actions(Order o, UserRole role) {
    const gap = SizedBox(height: 10);
    switch (role) {
      case UserRole.customer:
        return [
          if (o.status.isOpen && o.familyWhatsapp != null) ...[
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.whatsapp),
              onPressed: () => _resendWhatsapp(o),
              icon: const Icon(Icons.send_rounded),
              label: Text(o.whatsappOpened ? 'تواصل عبر واتساب' : 'إرسال الطلب عبر واتساب'),
            ),
            gap,
          ],
          OutlinedButton.icon(onPressed: () => _chat(o, role), icon: const Icon(Icons.chat_bubble_outline_rounded), label: const Text('مراسلة الأسرة')),
          if (o.status == OrderStatus.newOrder) ...[
            gap,
            TextButton(
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              onPressed: () async {
                if (await confirmAction(context, title: 'إلغاء الطلب؟', danger: true, confirm: 'إلغاء الطلب')) {
                  _setStatus(OrderStatus.cancelled, askWhy: true);
                }
              },
              child: const Text('إلغاء الطلب'),
            ),
          ],
        ];
      case UserRole.family:
        return [
          if (o.status == OrderStatus.newOrder) ...[
            BusyButton(label: 'قبول وبدء التجهيز', icon: Icons.check_rounded, onPressed: () => _setStatus(OrderStatus.preparing)),
            gap,
            BusyButton(label: 'اعتذار عن الطلب', outlined: true, onPressed: () => _setStatus(OrderStatus.rejected, askWhy: true)),
          ],
          if (o.status == OrderStatus.preparing) ...[
            BusyButton(label: 'الطلب جاهز', icon: Icons.inventory_2_outlined, onPressed: () => _setStatus(OrderStatus.ready)),
            gap,
            BusyButton(label: 'إلغاء', outlined: true, onPressed: () => _setStatus(OrderStatus.cancelled, askWhy: true)),
          ],
          if (o.status == OrderStatus.ready) ...[
            BusyButton(label: 'تم التسليم', icon: Icons.done_all_rounded, color: AppColors.success, onPressed: () => _setStatus(OrderStatus.completed)),
            gap,
          ],
          if (!o.paymentStatusPaid && !o.status.isClosedNegative) ...[
            gap,
            BusyButton(
              label: 'تأكيد استلام الدفع',
              outlined: true,
              icon: Icons.payments_outlined,
              onPressed: () async {
                try {
                  await Repos.orders.confirmPayment(o.id);
                  await _load();
                } catch (e) {
                  if (mounted) Toast.error(context, e);
                }
              },
            ),
          ],
          gap,
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.success),
            onPressed: () => WhatsAppService.open(o.customerPhone, 'مرحبًا ${o.customerName}، بخصوص طلبك ${o.code} من ${o.familyName ?? ''}'),
            icon: const Icon(Icons.phone_in_talk_outlined),
            label: const Text('تواصل مع العميل عبر واتساب'),
          ),
          gap,
          TextButton.icon(onPressed: () => _chat(o, role), icon: const Icon(Icons.support_agent_outlined), label: const Text('مشكلة في الطلب؟ راسل الإدارة')),
        ];
      case UserRole.admin:
        return [
          if (o.status.isOpen) ...[
            BusyButton(label: 'إكمال الطلب (حل نزاع)', outlined: true, onPressed: () => _setStatus(OrderStatus.completed)),
            gap,
            BusyButton(label: 'إلغاء الطلب إداريًا', color: AppColors.error, onPressed: () => _setStatus(OrderStatus.cancelled, askWhy: true)),
          ],
        ];
    }
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.bold = false});
  final String label;
  final String value;
  final bool bold;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Text(label, style: bold ? context.text.titleMedium : context.text.bodyMedium),
          const Spacer(),
          Text(value, style: bold ? context.text.titleMedium : context.text.bodyMedium),
        ]),
      );
}

class _Info extends StatelessWidget {
  const _Info(this.icon, this.label, this.value);
  final IconData icon;
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: AppColors.terracotta),
          const SizedBox(width: 10),
          SizedBox(width: 64, child: Text(label, style: context.text.bodySmall)),
          Expanded(child: Text(value, style: context.text.bodyMedium)),
        ]),
      );
}
