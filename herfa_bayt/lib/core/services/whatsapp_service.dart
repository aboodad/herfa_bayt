import 'package:url_launcher/url_launcher.dart';

import '../../data/models/order_models.dart';
import '../../state/cart_controller.dart';
import '../utils/formatters.dart';

/// بناء رسالة الطلب المنسقة وفتح واتساب الأسرة.
///
/// الخطوة 3 من دورة الطلب: بعد حفظ الطلب في Supabase برقم مرجعي
/// يُفتح wa.me برسالة فيها الأصناف والإجمالي والعنوان لتأكيد الدفع.
/// مرتبط بـ: شاشة إتمام الطلب (checkout_screen.dart) وتفاصيل الطلب (إعادة الإرسال).
class WhatsAppService {
  WhatsAppService._();

  /// نص الرسالة كما تصل للأسرة
  static String buildOrderMessage({
    required PlaceOrderResult result,
    required List<CartItem> items,
    required String customerName,
    required String customerPhone,
    required String deliveryLabel,
    required String paymentLabel,
    String? address,
    String? notes,
  }) {
    final b = StringBuffer()
      ..writeln('السلام عليكم ${result.storeName}')
      ..writeln('طلب جديد من تطبيق حِرفة وبيت')
      ..writeln('رقم الطلب: ${result.orderCode}')
      ..writeln('—————————');
    for (final i in items) {
      b.write('• ${i.productName}');
      if (i.variantName != null) b.write(' (${i.variantName})');
      b.writeln(' × ${i.quantity}');
      if (i.notes?.isNotEmpty ?? false) b.writeln('  ملاحظة: ${i.notes}');
    }
    b.writeln('—————————');
    if (result.discount > 0) b.writeln('الخصم: ${Fmt.price(result.discount)}');
    if (result.deliveryFee > 0) b.writeln('التوصيل: ${Fmt.price(result.deliveryFee)}');
    b
      ..writeln('الإجمالي: ${Fmt.price(result.total)}')
      ..writeln('الاستلام: $deliveryLabel')
      ..writeln('الدفع: $paymentLabel');
    if (address?.isNotEmpty ?? false) b.writeln('العنوان: $address');
    if (notes?.isNotEmpty ?? false) b.writeln('ملاحظات: $notes');
    b
      ..writeln('الاسم: $customerName')
      ..writeln('الجوال: $customerPhone');
    return b.toString();
  }

  /// رسالة مختصرة لإعادة التواصل بشأن طلب موجود
  static String followUpMessage(Order o) =>
      'السلام عليكم ${o.familyName ?? ''}\nبخصوص الطلب رقم ${o.code} (الإجمالي ${Fmt.price(o.total)}).';

  /// فتح محادثة واتساب. يعيد false إذا لم يكن واتساب مثبتًا
  static Future<bool> open(String phone, String message) async {
    final uri = Uri.parse('https://wa.me/${Fmt.whatsappDigits(phone)}?text=${Uri.encodeComponent(message)}');
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
