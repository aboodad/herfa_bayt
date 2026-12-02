import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'enums.dart';
import 'json_utils.dart';

/// متجر أسرة منتجة (جدول families).
class Family {
  const Family({
    required this.id,
    required this.ownerId,
    required this.storeName,
    required this.whatsappNumber,
    required this.status,
    this.bio,
    this.story,
    this.avatarUrl,
    this.coverUrl,
    this.cityId,
    this.cityName,
    this.rejectionReason,
    this.isOpen = true,
    this.workingFrom = '09:00',
    this.workingTo = '21:00',
    this.deliveryFee = 0,
    this.offersPickup = true,
    this.offersDelivery = true,
    this.ratingAvg = 0,
    this.ratingCount = 0,
    this.ordersCount = 0,
    this.createdAt,
  });

  final String id;
  final String ownerId;
  final String storeName;
  final String whatsappNumber;
  final FamilyStatus status;
  final String? bio;
  final String? story;
  final String? avatarUrl;
  final String? coverUrl;
  final int? cityId;
  final String? cityName;
  final String? rejectionReason;
  final bool isOpen;
  final String workingFrom;
  final String workingTo;
  final double deliveryFee;
  final bool offersPickup;
  final bool offersDelivery;
  final double ratingAvg;
  final int ratingCount;
  final int ordersCount;
  final DateTime? createdAt;

  factory Family.fromMap(Json m) {
    final hours = asJson(m['working_hours']) ?? const {};
    return Family(
      id: m['id'],
      ownerId: m['owner_id'] ?? '',
      storeName: m['store_name'] ?? '',
      whatsappNumber: m['whatsapp_number'] ?? '',
      status: FamilyStatus.from(m['status']),
      bio: m['bio'],
      story: m['story'],
      avatarUrl: m['avatar_url'],
      coverUrl: m['cover_url'],
      cityId: asIntOrNull(m['city_id']),
      cityName: asJson(m['cities'])?['name'],
      rejectionReason: m['rejection_reason'],
      isOpen: m['is_open'] ?? true,
      workingFrom: hours['from'] ?? '09:00',
      workingTo: hours['to'] ?? '21:00',
      deliveryFee: asDouble(m['delivery_fee']),
      offersPickup: m['offers_pickup'] ?? true,
      offersDelivery: m['offers_delivery'] ?? true,
      ratingAvg: asDouble(m['rating_avg']),
      ratingCount: asInt(m['rating_count']),
      ordersCount: asInt(m['orders_count']),
      createdAt: asDate(m['created_at']),
    );
  }
}

/// تصنيف ديناميكي يديره الأدمن (جدول categories).
class ProductCategory {
  const ProductCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    this.sortOrder = 0,
    this.isActive = true,
    this.requiresPrepTime = false,
  });

  final int id;
  final String name;
  final String icon;
  final Color color;
  final int sortOrder;
  final bool isActive;
  final bool requiresPrepTime;

  factory ProductCategory.fromMap(Json m) => ProductCategory(
        id: asInt(m['id']),
        name: m['name'] ?? '',
        icon: m['icon'] ?? 'category',
        color: AppColors.fromHex(m['color_hex']),
        sortOrder: asInt(m['sort_order']),
        isActive: m['is_active'] ?? true,
        requiresPrepTime: m['requires_prep_time'] ?? false,
      );

  Json toMap() => {
        'name': name,
        'icon': icon,
        'color_hex': AppColors.toHex(color),
        'sort_order': sortOrder,
        'is_active': isActive,
        'requires_prep_time': requiresPrepTime,
      };
}

/// خيار منتج (حجم/نكهة) بسعر خاص (جدول product_variants).
class ProductVariant {
  const ProductVariant({this.id, required this.name, required this.price});
  final int? id;
  final String name;
  final double price;
  factory ProductVariant.fromMap(Json m) => ProductVariant(id: asIntOrNull(m['id']), name: m['name'], price: asDouble(m['price']));
}

/// عرض خصم على منتج (جدول offers).
class Offer {
  const Offer({
    required this.id,
    required this.productId,
    required this.familyId,
    required this.discountType,
    required this.discountValue,
    required this.startAt,
    required this.endAt,
    this.maxQty,
    this.soldQty = 0,
    this.isActive = true,
    this.productName,
  });

  final String id;
  final String productId;
  final String familyId;
  final DiscountType discountType;
  final double discountValue;
  final DateTime startAt;
  final DateTime endAt;
  final int? maxQty;
  final int soldQty;
  final bool isActive;
  final String? productName;

  /// هل العرض ساري الآن؟
  bool get isLive {
    final now = DateTime.now();
    return isActive && now.isAfter(startAt) && now.isBefore(endAt) && (maxQty == null || soldQty < maxQty!);
  }

  int? get remainingQty => maxQty == null ? null : (maxQty! - soldQty).clamp(0, maxQty!);

  /// تطبيق الخصم على سعر (نفس منطق الدالة apply_discount في قاعدة البيانات)
  double apply(double price) {
    final v = discountType == DiscountType.percent ? price * (1 - discountValue.clamp(0, 100) / 100) : price - discountValue;
    return v < 0 ? 0 : double.parse(v.toStringAsFixed(2));
  }

  String get label => discountType == DiscountType.percent ? 'خصم ${discountValue.toStringAsFixed(0)}٪' : 'وفّر ${discountValue.toStringAsFixed(0)}';

  factory Offer.fromMap(Json m) => Offer(
        id: m['id'],
        productId: m['product_id'],
        familyId: m['family_id'],
        discountType: DiscountType.from(m['discount_type']),
        discountValue: asDouble(m['discount_value']),
        startAt: asDate(m['start_at']) ?? DateTime.now(),
        endAt: asDate(m['end_at']) ?? DateTime.now(),
        maxQty: asIntOrNull(m['max_qty']),
        soldQty: asInt(m['sold_qty']),
        isActive: m['is_active'] ?? true,
        productName: asJson(m['products'])?['name'],
      );
}

/// منتج مع صوره وخياراته وأسرته وعرضه الحالي (جدول products + علاقاته).
class Product {
  const Product({
    required this.id,
    required this.familyId,
    required this.categoryId,
    required this.name,
    required this.price,
    required this.moderationStatus,
    this.description,
    this.prepTimeText,
    this.stockQty,
    this.isAvailable = true,
    this.rejectionReason,
    this.pendingChanges,
    this.ratingAvg = 0,
    this.ratingCount = 0,
    this.images = const [],
    this.variants = const [],
    this.familyName,
    this.familyAvatar,
    this.familyIsOpen = true,
    this.familyCityId,
    this.categoryName,
    this.offer,
    this.createdAt,
  });

  final String id;
  final String familyId;
  final int categoryId;
  final String name;
  final double price;
  final ModerationStatus moderationStatus;
  final String? description;
  final String? prepTimeText;
  final int? stockQty;
  final bool isAvailable;
  final String? rejectionReason;
  final Json? pendingChanges;
  final double ratingAvg;
  final int ratingCount;
  final List<String> images;
  final List<ProductVariant> variants;
  final String? familyName;
  final String? familyAvatar;
  final bool familyIsOpen;
  final int? familyCityId;
  final String? categoryName;
  final Offer? offer;
  final DateTime? createdAt;

  String? get coverImage => images.isEmpty ? null : images.first;
  bool get hasOffer => offer?.isLive ?? false;
  bool get hasPendingChanges => pendingChanges != null;
  bool get canOrder => isAvailable && familyIsOpen && moderationStatus == ModerationStatus.approved;

  /// السعر الأساسي للخيار المختار (أو سعر المنتج)
  double basePrice([ProductVariant? v]) => v?.price ?? price;

  /// السعر بعد العرض (تقديري للعرض فقط؛ السعر النهائي يُحسب في الخادم)
  double finalPrice([ProductVariant? v]) => hasOffer ? offer!.apply(basePrice(v)) : basePrice(v);

  factory Product.fromMap(Json m) {
    final images = asJsonList(m['product_images'])..sort((a, b) => asInt(a['sort_order']).compareTo(asInt(b['sort_order'])));
    final variants = asJsonList(m['product_variants'])..sort((a, b) => asInt(a['sort_order']).compareTo(asInt(b['sort_order'])));
    final family = asJson(m['families']);
    final offers = asJsonList(m['offers']).map(Offer.fromMap).where((o) => o.isLive).toList();
    return Product(
      id: m['id'],
      familyId: m['family_id'],
      categoryId: asInt(m['category_id']),
      name: m['name'] ?? '',
      price: asDouble(m['price']),
      moderationStatus: ModerationStatus.from(m['moderation_status']),
      description: m['description'],
      prepTimeText: m['prep_time_text'],
      stockQty: asIntOrNull(m['stock_qty']),
      isAvailable: m['is_available'] ?? true,
      rejectionReason: m['rejection_reason'],
      pendingChanges: asJson(m['pending_changes']),
      ratingAvg: asDouble(m['rating_avg']),
      ratingCount: asInt(m['rating_count']),
      images: images.map((e) => e['url'] as String).toList(),
      variants: variants.map(ProductVariant.fromMap).toList(),
      familyName: family?['store_name'],
      familyAvatar: family?['avatar_url'],
      familyIsOpen: family?['is_open'] ?? true,
      familyCityId: asIntOrNull(family?['city_id']),
      categoryName: asJson(m['categories'])?['name'],
      offer: offers.isEmpty ? null : offers.first,
      createdAt: asDate(m['created_at']),
    );
  }
}

/// كوبون خصم (جدول coupons).
class Coupon {
  const Coupon({
    required this.id,
    required this.code,
    required this.discountType,
    required this.value,
    this.minOrder = 0,
    this.usageLimit,
    this.usedCount = 0,
    this.expiresAt,
    this.isActive = true,
    this.familyId,
  });

  final String id;
  final String code;
  final DiscountType discountType;
  final double value;
  final double minOrder;
  final int? usageLimit;
  final int usedCount;
  final DateTime? expiresAt;
  final bool isActive;
  final String? familyId;

  factory Coupon.fromMap(Json m) => Coupon(
        id: m['id'],
        code: m['code'],
        discountType: DiscountType.from(m['discount_type']),
        value: asDouble(m['value']),
        minOrder: asDouble(m['min_order']),
        usageLimit: asIntOrNull(m['usage_limit']),
        usedCount: asInt(m['used_count']),
        expiresAt: asDate(m['expires_at']),
        isActive: m['is_active'] ?? true,
        familyId: m['family_id'],
      );
}

/// بطاقة إعلان في الصفحة الرئيسية (جدول ads).
class AdBanner {
  const AdBanner({
    required this.id,
    required this.title,
    required this.adType,
    required this.status,
    required this.startAt,
    required this.endAt,
    this.subtitle,
    this.badgeText,
    this.imageUrl,
    this.targetId,
    this.url,
    this.ownerFamilyId,
    this.ownerFamilyName,
    this.showCountdown = false,
    this.sortOrder = 0,
    this.rejectionReason,
    this.views = 0,
    this.clicks = 0,
  });

  final String id;
  final String title;
  final AdType adType;
  final ModerationStatus status;
  final DateTime startAt;
  final DateTime endAt;
  final String? subtitle;
  final String? badgeText;
  final String? imageUrl;
  final String? targetId;
  final String? url;
  final String? ownerFamilyId;
  final String? ownerFamilyName;
  final bool showCountdown;
  final int sortOrder;
  final String? rejectionReason;
  final int views;
  final int clicks;

  bool get isLive {
    final now = DateTime.now();
    return status == ModerationStatus.approved && now.isAfter(startAt) && now.isBefore(endAt);
  }

  bool get isSponsored => ownerFamilyId != null;

  factory AdBanner.fromMap(Json m) => AdBanner(
        id: m['id'],
        title: m['title'] ?? '',
        adType: AdType.from(m['ad_type']),
        status: ModerationStatus.from(m['status']),
        startAt: asDate(m['start_at']) ?? DateTime.now(),
        endAt: asDate(m['end_at']) ?? DateTime.now(),
        subtitle: m['subtitle'],
        badgeText: m['badge_text'],
        imageUrl: m['image_url'],
        targetId: m['target_id'],
        url: m['url'],
        ownerFamilyId: m['owner_family_id'],
        ownerFamilyName: asJson(m['families'])?['store_name'],
        showCountdown: m['show_countdown'] ?? false,
        sortOrder: asInt(m['sort_order']),
        rejectionReason: m['rejection_reason'],
        views: asInt(m['views_count']),
        clicks: asInt(m['clicks_count']),
      );
}

/// تقييم عميل لمنتج بعد اكتمال الطلب (جدول reviews).
class Review {
  const Review({
    required this.id,
    required this.rating,
    this.comment,
    this.customerName,
    this.imageUrl,
    this.familyReply,
    this.productName,
    this.isVisible = true,
    this.createdAt,
  });

  final String id;
  final int rating;
  final String? comment;
  final String? customerName;
  final String? imageUrl;
  final String? familyReply;
  final String? productName;
  final bool isVisible;
  final DateTime? createdAt;

  factory Review.fromMap(Json m) => Review(
        id: m['id'],
        rating: asInt(m['rating']),
        comment: m['comment'],
        customerName: m['customer_name'],
        imageUrl: m['image_url'],
        familyReply: m['family_reply'],
        productName: asJson(m['products'])?['name'],
        isVisible: m['is_visible'] ?? true,
        createdAt: asDate(m['created_at']),
      );
}
