import 'package:supabase_flutter/supabase_flutter.dart';

import '../../state/cart_controller.dart';
import '../models/enums.dart';
import '../models/order_models.dart';

/// دورة الطلب كاملة.
///
/// الإنشاء يتم عبر الدالة place_order في الخادم (تحسب الأسعار والخصومات بنفسها
/// ولا تثق بأي سعر يرسله التطبيق)، وتغيير الحالة عبر update_order_status
/// التي تفرض الانتقالات المسموحة لكل دور.
/// مرتبط بـ: السلة وإتمام الطلب، طلباتي، طلبات الأسرة، مراقبة الطلبات للأدمن.
class OrderRepository {
  SupabaseClient get _db => Supabase.instance.client;

  static const _detailSelect =
      '*, order_items(*), order_status_history(*), families(store_name, whatsapp_number), reviews(product_id)';

  /// الخطوة 2 من دورة الطلب: حفظ الطلب وتوليد رقم مرجعي فريد
  Future<PlaceOrderResult> placeOrder({
    required String familyId,
    required List<CartItem> items,
    required PaymentMethod payment,
    required DeliveryType delivery,
    required String customerName,
    required String customerPhone,
    String? address,
    String? notes,
    DateTime? scheduledAt,
    String? couponCode,
  }) async {
    final res = await _db.rpc('place_order', params: {
      'p_family_id': familyId,
      'p_items': items.map((i) => i.toOrderJson()).toList(),
      'p_payment_method': payment.db,
      'p_delivery_type': delivery.db,
      'p_customer_name': customerName,
      'p_customer_phone': customerPhone,
      'p_address': address,
      'p_notes': notes,
      'p_scheduled_at': scheduledAt?.toUtc().toIso8601String(),
      'p_coupon_code': couponCode,
    });
    return PlaceOrderResult.fromMap(Map<String, dynamic>.from(res as Map));
  }

  Future<void> markWhatsappOpened(String orderId) => _db.rpc('mark_whatsapp_opened', params: {'p_order_id': orderId});

  /// طلبات العميل الحالي
  Future<List<Order>> myOrders() async {
    final rows = await _db
        .from('orders')
        .select('*, order_items(*), families(store_name, whatsapp_number)')
        .eq('customer_id', _db.auth.currentUser!.id)
        .order('created_at', ascending: false);
    return rows.map(Order.fromMap).toList();
  }

  /// طلبات متجر الأسرة (مع فلتر حالة اختياري)
  Future<List<Order>> familyOrders(String familyId, {List<OrderStatus>? statuses}) async {
    var q = _db.from('orders').select('*, order_items(*)').eq('family_id', familyId);
    if (statuses != null) q = q.inFilter('status', statuses.map((s) => s.db).toList());
    final rows = await q.order('created_at', ascending: false).limit(100);
    return rows.map(Order.fromMap).toList();
  }

  /// كل الطلبات (للأدمن)
  Future<List<Order>> allOrders({OrderStatus? status, String? search}) async {
    var q = _db.from('orders').select('*, order_items(*), families(store_name, whatsapp_number)');
    if (status != null) q = q.eq('status', status.db);
    if (search?.trim().isNotEmpty ?? false) {
      q = q.or('order_code.ilike.%${search!.trim()}%,customer_name.ilike.%${search.trim()}%');
    }
    final rows = await q.order('created_at', ascending: false).limit(150);
    return rows.map(Order.fromMap).toList();
  }

  Future<Order?> orderById(String id) async {
    final row = await _db.from('orders').select(_detailSelect).eq('id', id).maybeSingle();
    return row == null ? null : Order.fromMap(row);
  }

  /// بث لحظي لتغيّر طلبات الأسرة (لظهور الطلب الجديد فورًا دون تحديث يدوي)
  Stream<List<Map<String, dynamic>>> familyOrdersStream(String familyId) =>
      _db.from('orders').stream(primaryKey: ['id']).eq('family_id', familyId).order('created_at');

  /// بث لحظي لطلب واحد (شاشة تفاصيل الطلب للعميل)
  Stream<List<Map<String, dynamic>>> orderStream(String orderId) =>
      _db.from('orders').stream(primaryKey: ['id']).eq('id', orderId);

  /// الخطوة 4 من دورة الطلب: تحديث الحالة (قيد التجهيز ← جاهز ← مكتمل)
  Future<void> updateStatus(String orderId, OrderStatus status, {String? reason}) =>
      _db.rpc('update_order_status', params: {'p_order_id': orderId, 'p_status': status.db, 'p_reason': reason});

  Future<void> confirmPayment(String orderId) => _db.rpc('confirm_order_payment', params: {'p_order_id': orderId});

  /// تقييم منتج بعد اكتمال الطلب
  Future<void> submitReview({required String orderId, required String productId, required int rating, String? comment, String? imageUrl}) =>
      _db.rpc('submit_review', params: {
        'p_order_id': orderId,
        'p_product_id': productId,
        'p_rating': rating,
        'p_comment': comment,
        'p_image_url': imageUrl,
      });

  Future<void> replyToReview(String reviewId, String reply) => _db.rpc('reply_review', params: {'p_review_id': reviewId, 'p_reply': reply});
}
