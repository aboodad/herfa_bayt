import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/services/whatsapp_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/user_models.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/cart_controller.dart';
import '../../../state/session_controller.dart';
import '../../auth/auth_widgets.dart';

/// إتمام الطلب — الخطوات 1 ← 2 ← 3 من دورة الطلب:
///  1) يكمل العميل: الاسم، الجوال، الاستلام (توصيل/من المنزل)، العنوان، الدفع، الموعد، الكوبون، الملاحظات
///  2) place_order يحفظ الطلب في Supabase برقم مرجعي ويحسب الإجمالي الحقيقي
///  3) يُفتح واتساب الأسرة برسالة منسقة لتأكيد الدفع
/// بعدها تُفرغ السلة ويُنقل العميل لتفاصيل الطلب.
/// مرتبط بـ: OrderRepository.placeOrder، WhatsAppService، CustomerRepository.addresses.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: Provider.of<SessionController>(context, listen: false).profile?.fullName);
  late final _phone = TextEditingController(text: Provider.of<SessionController>(context, listen: false).profile?.phone);
  final _address = TextEditingController();
  final _notes = TextEditingController();
  final _coupon = TextEditingController();
  DeliveryType _delivery = DeliveryType.delivery;
  PaymentMethod _payment = PaymentMethod.cash;
  DateTime? _scheduled;
  Family? _family;
  List<Address> _addresses = [];

  @override
  void initState() {
    super.initState();
    final cart = Provider.of<CartController>(context, listen: false);
    Repos.catalog.familyById(cart.familyId!).then((f) {
      if (!mounted || f == null) return;
      setState(() {
        _family = f;
        if (!f.offersDelivery) _delivery = DeliveryType.pickup;
      });
    });
    if (!Provider.of<SessionController>(context, listen: false).isGuest) {
      Repos.customer.addresses().then((list) {
        if (!mounted) return;
        setState(() => _addresses = list);
        final def = list.where((a) => a.isDefault).firstOrNull ?? list.firstOrNull;
        if (def != null && _address.text.isEmpty) _address.text = def.fullText;
      });
    }
  }

  Future<void> _pickSchedule() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, firstDate: now, lastDate: now.add(const Duration(days: 30)), initialDate: now.add(const Duration(days: 1)));
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 16, minute: 0));
    if (t == null) return;
    setState(() => _scheduled = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final cart = Provider.of<CartController>(context, listen: false);
    final items = List<CartItem>.from(cart.items);
    final phone = Validators.normalizePhone(_phone.text);
    final address = _delivery == DeliveryType.delivery ? _address.text.trim() : null;
    try {
      // الخطوة 2: الحفظ في قاعدة البيانات
      final result = await Repos.orders.placeOrder(
        familyId: cart.familyId!,
        items: items,
        payment: _payment,
        delivery: _delivery,
        customerName: _name.text.trim(),
        customerPhone: phone,
        address: address,
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        scheduledAt: _scheduled,
        couponCode: _coupon.text.trim().isEmpty ? null : _coupon.text.trim(),
      );
      cart.clear();

      // الخطوة 3: التحويل لواتساب برسالة منسقة
      final message = WhatsAppService.buildOrderMessage(
        result: result,
        items: items,
        customerName: _name.text.trim(),
        customerPhone: phone,
        deliveryLabel: _delivery.label + (_scheduled != null ? ' (${Fmt.dateTime(_scheduled!)})' : ''),
        paymentLabel: _payment.label,
        address: address,
        notes: _notes.text.trim(),
      );
      final opened = await WhatsAppService.open(result.whatsappNumber, message);
      if (opened) Repos.orders.markWhatsappOpened(result.orderId).ignore();
      if (!mounted) return;
      if (!opened) Toast.show(context, 'تعذر فتح واتساب، يمكنك الإرسال لاحقًا من تفاصيل الطلب', error: true);
      context.go('/customer');
      context.push('/order/${result.orderId}');
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartController>();
    final fee = _delivery == DeliveryType.delivery ? (_family?.deliveryFee ?? 0) : 0.0;
    if (cart.isEmpty) return const Scaffold(body: AppLoader());

    return Scaffold(
      appBar: AppBar(title: const Text('إتمام الطلب')),
      body: Form(
        key: _form,
        child: ListView(padding: Insets.screen.copyWith(bottom: 24), children: [
          _Step(no: '١', title: 'بيانات التواصل'),
          TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'الاسم'), validator: (v) => Validators.required(v, 'الاسم')),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'رقم الجوال'),
            validator: Validators.phone,
          ),

          _Step(no: '٢', title: 'طريقة الاستلام'),
          SegmentedButton<DeliveryType>(
            segments: [
              ButtonSegment(
                value: DeliveryType.delivery,
                enabled: _family?.offersDelivery ?? true,
                icon: const Icon(Icons.delivery_dining_outlined),
                label: Text(DeliveryType.delivery.label),
              ),
              ButtonSegment(
                value: DeliveryType.pickup,
                enabled: _family?.offersPickup ?? true,
                icon: const Icon(Icons.home_work_outlined),
                label: Text(DeliveryType.pickup.label),
              ),
            ],
            selected: {_delivery},
            onSelectionChanged: (s) => setState(() => _delivery = s.first),
          ),
          if (_delivery == DeliveryType.delivery) ...[
            const SizedBox(height: 12),
            if (_addresses.isNotEmpty)
              Wrap(spacing: 8, children: [
                for (final a in _addresses) ActionChip(avatar: const Icon(Icons.place_outlined, size: 16), label: Text(a.label), onPressed: () => _address.text = a.fullText),
              ]),
            const SizedBox(height: 8),
            TextFormField(
              controller: _address,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'العنوان بالتفصيل', hintText: 'المدينة - الحي - أقرب معلم'),
              validator: (v) => _delivery == DeliveryType.delivery ? Validators.required(v, 'العنوان') : null,
            ),
          ],
          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_outlined, color: AppColors.indigo),
            title: Text(_scheduled == null ? 'في أقرب وقت' : Fmt.dateTime(_scheduled!)),
            subtitle: const Text('موعد مفضل للاستلام (للطلبات المسبقة)'),
            trailing: _scheduled == null
                ? TextButton(onPressed: _pickSchedule, child: const Text('تحديد'))
                : IconButton(onPressed: () => setState(() => _scheduled = null), icon: const Icon(Icons.close_rounded)),
          ),

          _Step(no: '٣', title: 'طريقة الدفع المفضلة'),
          for (final m in PaymentMethod.values)
            RadioListTile<PaymentMethod>(
              contentPadding: EdgeInsets.zero,
              value: m,
              groupValue: _payment,
              onChanged: (v) => setState(() => _payment = v!),
              title: Text(m.label),
            ),
          Text('يتم الاتفاق على الدفع مباشرة مع الأسرة عبر واتساب', style: context.text.bodySmall),

          _Step(no: '٤', title: 'كوبون وملاحظات'),
          TextFormField(
            controller: _coupon,
            textCapitalization: TextCapitalization.characters,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'كوبون خصم (اختياري)', prefixIcon: Icon(Icons.confirmation_number_outlined)),
          ),
          const SizedBox(height: 12),
          TextFormField(controller: _notes, maxLines: 2, decoration: const InputDecoration(labelText: 'ملاحظات للأسرة (اختياري)')),

          // الملخص
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(border: Border.all(color: context.line), borderRadius: Radii.card),
            child: Column(children: [
              for (final i in cart.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(children: [
                    Expanded(child: Text('${i.productName}${i.variantName != null ? ' (${i.variantName})' : ''} × ${i.quantity}', style: context.text.bodyMedium)),
                    Text(Fmt.price(i.lineTotal), style: context.text.bodyMedium),
                  ]),
                ),
              Divider(color: context.line, height: 20),
              _SumRow('المنتجات', Fmt.price(cart.subtotal)),
              _SumRow('التوصيل', fee == 0 ? 'مجاني' : Fmt.price(fee)),
              if (_coupon.text.isNotEmpty) const _SumRow('الكوبون', 'يُحسب عند الإرسال'),
              const SizedBox(height: 6),
              _SumRow('الإجمالي التقديري', Fmt.price(cart.subtotal + fee), bold: true),
            ]),
          ),
        ]),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: BusyButton(label: 'إرسال الطلب عبر واتساب', icon: Icons.send_rounded, color: AppColors.whatsapp, onPressed: _submit),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.no, required this.title});
  final String no;
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 12),
        child: Row(children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: AppColors.terracotta, shape: BoxShape.circle),
            child: Text(no, style: context.text.labelMedium?.copyWith(color: Colors.white)),
          ),
          const SizedBox(width: 10),
          Text(title, style: context.text.titleMedium),
        ]),
      );
}

class _SumRow extends StatelessWidget {
  const _SumRow(this.label, this.value, {this.bold = false});
  final String label;
  final String value;
  final bool bold;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Text(label, style: bold ? context.text.titleMedium : context.text.bodyMedium),
          const Spacer(),
          Text(value, style: bold ? context.text.titleMedium : context.text.bodyMedium),
        ]),
      );
}
