import 'enums.dart';
import 'json_utils.dart';

/// صنف داخل طلب (جدول order_items). الاسم والسعر محفوظان كنسخة وقت الطلب.
class OrderItem {
  const OrderItem({
    required this.productName,
    required this.unitPrice,
    required this.quantity,
    required this.lineTotal,
    this.productId,
    this.variantName,
    this.notes,
  });

  final String? productId;
  final String productName;
  final String? variantName;
  final double unitPrice;
  final int quantity;
  final double lineTotal;
  final String? notes;

  factory OrderItem.fromMap(Json m) => OrderItem(
        productId: m['product_id'],
        productName: m['product_name'] ?? '',
        variantName: m['variant_name'],
        unitPrice: asDouble(m['unit_price']),
        quantity: asInt(m['quantity'], 1),
        lineTotal: asDouble(m['line_total']),
        notes: m['notes'],
      );
}

/// سجل تغيّر حالة الطلب (جدول order_status_history)
class OrderHistoryEntry {
  const OrderHistoryEntry(this.status, this.at, this.note);
  final OrderStatus status;
  final DateTime at;
  final String? note;
  factory OrderHistoryEntry.fromMap(Json m) =>
      OrderHistoryEntry(OrderStatus.from(m['status']), asDate(m['created_at']) ?? DateTime.now(), m['note']);
}

/// الطلب الكامل (جدول orders مع الأصناف والسجل واسم الأسرة).
class Order {
  const Order({
    required this.id,
    required this.code,
    required this.status,
    required this.paymentMethod,
    required this.paymentStatusPaid,
    required this.deliveryType,
    required this.customerName,
    required this.customerPhone,
    required this.subtotal,
    required this.discount,
    required this.deliveryFee,
    required this.total,
    required this.createdAt,
    this.customerId,
    this.familyId,
    this.familyName,
    this.familyWhatsapp,
    this.address,
    this.notes,
    this.scheduledAt,
    this.couponCode,
    this.cancelReason,
    this.whatsappOpened = false,
    this.items = const [],
    this.history = const [],
    this.reviewedProductIds = const {},
  });

  final String id;
  final String code;
  final OrderStatus status;
  final PaymentMethod paymentMethod;
  final bool paymentStatusPaid;
  final DeliveryType deliveryType;
  final String customerName;
  final String customerPhone;
  final double subtotal;
  final double discount;
  final double deliveryFee;
  final double total;
  final DateTime createdAt;
  final String? customerId;
  final String? familyId;
  final String? familyName;
  final String? familyWhatsapp;
  final String? address;
  final String? notes;
  final DateTime? scheduledAt;
  final String? couponCode;
  final String? cancelReason;
  final bool whatsappOpened;
  final List<OrderItem> items;
  final List<OrderHistoryEntry> history;
  final Set<String> reviewedProductIds;

  int get itemsCount => items.fold(0, (s, i) => s + i.quantity);

  factory Order.fromMap(Json m) {
    final family = asJson(m['families']);
    final history = asJsonList(m['order_status_history']).map(OrderHistoryEntry.fromMap).toList()
      ..sort((a, b) => a.at.compareTo(b.at));
    return Order(
      id: m['id'],
      code: m['order_code'] ?? '',
      status: OrderStatus.from(m['status']),
      paymentMethod: PaymentMethod.from(m['payment_method']),
      paymentStatusPaid: m['payment_status'] == 'paid',
      deliveryType: DeliveryType.from(m['delivery_type']),
      customerName: m['customer_name'] ?? '',
      customerPhone: m['customer_phone'] ?? '',
      subtotal: asDouble(m['subtotal']),
      discount: asDouble(m['discount_amount']),
      deliveryFee: asDouble(m['delivery_fee']),
      total: asDouble(m['total_amount']),
      createdAt: asDate(m['created_at']) ?? DateTime.now(),
      customerId: m['customer_id'],
      familyId: m['family_id'],
      familyName: family?['store_name'],
      familyWhatsapp: family?['whatsapp_number'],
      address: m['address_text'],
      notes: m['notes'],
      scheduledAt: asDate(m['scheduled_at']),
      couponCode: m['coupon_code'],
      cancelReason: m['cancel_reason'],
      whatsappOpened: m['whatsapp_opened_at'] != null,
      items: asJsonList(m['order_items']).map(OrderItem.fromMap).toList(),
      history: history,
      reviewedProductIds: asJsonList(m['reviews']).map((r) => r['product_id'] as String).toSet(),
    );
  }
}

/// نتيجة إنشاء طلب (ما تعيده الدالة place_order) — تُستخدم لبناء رسالة واتساب.
class PlaceOrderResult {
  const PlaceOrderResult({
    required this.orderId,
    required this.orderCode,
    required this.subtotal,
    required this.discount,
    required this.deliveryFee,
    required this.total,
    required this.whatsappNumber,
    required this.storeName,
  });

  final String orderId;
  final String orderCode;
  final double subtotal;
  final double discount;
  final double deliveryFee;
  final double total;
  final String whatsappNumber;
  final String storeName;

  factory PlaceOrderResult.fromMap(Json m) => PlaceOrderResult(
        orderId: m['order_id'],
        orderCode: m['order_code'],
        subtotal: asDouble(m['subtotal']),
        discount: asDouble(m['discount']),
        deliveryFee: asDouble(m['delivery_fee']),
        total: asDouble(m['total']),
        whatsappNumber: m['whatsapp_number'] ?? '',
        storeName: m['store_name'] ?? '',
      );
}
