import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models/catalog_models.dart';

/// صنف في السلة (نسخة مبسطة من المنتج تكفي للعرض وإرسال الطلب)
class CartItem {
  CartItem({
    required this.productId,
    required this.productName,
    required this.familyId,
    required this.familyName,
    required this.unitPrice,
    required this.quantity,
    this.originalPrice,
    this.variantId,
    this.variantName,
    this.imageUrl,
    this.notes,
  });

  final String productId;
  final String productName;
  final String familyId;
  final String familyName;
  final double unitPrice; // بعد العرض (تقديري)
  final double? originalPrice; // قبل العرض
  int quantity;
  final int? variantId;
  final String? variantName;
  final String? imageUrl;
  String? notes;

  /// مفتاح فريد: نفس المنتج بخيار مختلف = صنف مختلف
  String get key => '$productId:${variantId ?? 0}';
  double get lineTotal => unitPrice * quantity;

  /// الشكل المرسل للدالة place_order
  Map<String, dynamic> toOrderJson() => {
        'product_id': productId,
        'variant_id': variantId,
        'quantity': quantity,
        'notes': notes,
      };

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'productName': productName,
        'familyId': familyId,
        'familyName': familyName,
        'unitPrice': unitPrice,
        'originalPrice': originalPrice,
        'quantity': quantity,
        'variantId': variantId,
        'variantName': variantName,
        'imageUrl': imageUrl,
        'notes': notes,
      };

  factory CartItem.fromJson(Map<String, dynamic> j) => CartItem(
        productId: j['productId'],
        productName: j['productName'],
        familyId: j['familyId'],
        familyName: j['familyName'],
        unitPrice: (j['unitPrice'] as num).toDouble(),
        originalPrice: (j['originalPrice'] as num?)?.toDouble(),
        quantity: j['quantity'],
        variantId: j['variantId'],
        variantName: j['variantName'],
        imageUrl: j['imageUrl'],
        notes: j['notes'],
      );
}

/// نتيجة محاولة الإضافة للسلة
enum AddResult { added, otherFamily }

/// السلة.
///
/// القاعدة الأساسية: السلة لأسرة واحدة فقط في كل طلب، ليصل الطلب
/// لرقم واتساب الأسرة الصحيح دون تشتيت. تُحفظ محليًا حتى لا تضيع عند إغلاق التطبيق.
/// مرتبط بـ: صفحة المنتج (إضافة)، شاشة السلة، إتمام الطلب، شارة العدد في شريط التنقل.
class CartController extends ChangeNotifier {
  static const _prefsKey = 'cart_v1';
  final List<CartItem> _items = [];

  List<CartItem> get items => List.unmodifiable(_items);
  bool get isEmpty => _items.isEmpty;
  int get count => _items.fold(0, (s, i) => s + i.quantity);
  double get subtotal => _items.fold(0, (s, i) => s + i.lineTotal);
  String? get familyId => _items.isEmpty ? null : _items.first.familyId;
  String? get familyName => _items.isEmpty ? null : _items.first.familyName;

  Future<void> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_prefsKey);
    if (raw == null) return;
    try {
      _items
        ..clear()
        ..addAll((jsonDecode(raw) as List).map((e) => CartItem.fromJson(Map<String, dynamic>.from(e))));
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _save() async =>
      (await SharedPreferences.getInstance()).setString(_prefsKey, jsonEncode(_items.map((e) => e.toJson()).toList()));

  /// إضافة منتج. إذا كانت السلة من أسرة أخرى يعيد otherFamily لتسأل الواجهة المستخدم
  AddResult add(Product p, {ProductVariant? variant, int quantity = 1, String? notes, bool replaceCart = false}) {
    if (!isEmpty && familyId != p.familyId) {
      if (!replaceCart) return AddResult.otherFamily;
      _items.clear();
    }
    final item = CartItem(
      productId: p.id,
      productName: p.name,
      familyId: p.familyId,
      familyName: p.familyName ?? '',
      unitPrice: p.finalPrice(variant),
      originalPrice: p.hasOffer ? p.basePrice(variant) : null,
      quantity: quantity,
      variantId: variant?.id,
      variantName: variant?.name,
      imageUrl: p.coverImage,
      notes: notes,
    );
    final existing = _items.indexWhere((i) => i.key == item.key);
    if (existing >= 0) {
      _items[existing].quantity += quantity;
      if (notes?.isNotEmpty ?? false) _items[existing].notes = notes;
    } else {
      _items.add(item);
    }
    _save();
    notifyListeners();
    return AddResult.added;
  }

  void setQuantity(CartItem item, int qty) {
    if (qty <= 0) {
      _items.remove(item);
    } else {
      item.quantity = qty;
    }
    _save();
    notifyListeners();
  }

  void setNotes(CartItem item, String notes) {
    item.notes = notes;
    _save();
    notifyListeners();
  }

  void clear() {
    _items.clear();
    _save();
    notifyListeners();
  }
}
