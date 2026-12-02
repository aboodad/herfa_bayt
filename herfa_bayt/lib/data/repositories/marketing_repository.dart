import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/catalog_models.dart';
import '../models/enums.dart';

/// الإعلانات والعروض والكوبونات.
///
/// دورة حياة الإعلان: الأسرة ترسل طلب إعلان ← يدخل بحالة pending_review
/// (المشغل guard_ad_write) ← الأدمن يعتمد ويحدد المدة والترتيب (moderate_ad)
/// ← يظهر تلقائيًا بين تاريخي البداية والنهاية ← تُسجل المشاهدات والنقرات.
/// مرتبط بـ: كاروسيل الرئيسية، عروض اليوم، عروض الأسرة، إدارة الإعلانات للأدمن.
class MarketingRepository {
  SupabaseClient get _db => Supabase.instance.client;

  // ---------------- الإعلانات ----------------

  /// الإعلانات السارية للكاروسيل (حد أقصى 6 بطاقات)
  Future<List<AdBanner>> liveAds({int? cityId}) async {
    final now = DateTime.now().toUtc().toIso8601String();
    var q = _db.from('ads').select().eq('status', 'approved').lte('start_at', now).gte('end_at', now);
    if (cityId != null) q = q.or('city_id.is.null,city_id.eq.$cityId');
    final rows = await q.order('sort_order').limit(6);
    return rows.map(AdBanner.fromMap).toList();
  }

  Future<void> trackAd(String adId, String event) => _db.rpc('track_ad_event', params: {'p_ad_id': adId, 'p_event': event});

  /// كل الإعلانات (للأدمن) أو إعلانات الأسرة
  Future<List<AdBanner>> allAds({String? familyId}) async {
    var q = _db.from('ads').select('*, families(store_name)');
    if (familyId != null) q = q.eq('owner_family_id', familyId);
    final rows = await q.order('created_at', ascending: false);
    return rows.map(AdBanner.fromMap).toList();
  }

  /// إنشاء إعلان (الأدمن: ينشر مباشرة إذا status=approved، الأسرة: يتحول لطلب مراجعة)
  Future<void> createAd({
    required String title,
    String? subtitle,
    String? badgeText,
    String? imageUrl,
    required AdType type,
    String? targetId,
    String? url,
    required DateTime startAt,
    required DateTime endAt,
    bool showCountdown = false,
    int sortOrder = 0,
    bool publishNow = false,
  }) =>
      _db.from('ads').insert({
        'title': title,
        'subtitle': subtitle,
        'badge_text': badgeText,
        'image_url': imageUrl,
        'ad_type': type.db,
        'target_id': targetId,
        'url': url,
        'start_at': startAt.toUtc().toIso8601String(),
        'end_at': endAt.toUtc().toIso8601String(),
        'show_countdown': showCountdown,
        'sort_order': sortOrder,
        if (publishNow) 'status': 'approved',
      });

  Future<void> moderateAd(String adId, bool approve, {String? reason, DateTime? start, DateTime? end, int? sortOrder}) =>
      _db.rpc('moderate_ad', params: {
        'p_ad_id': adId,
        'p_approve': approve,
        'p_reason': reason,
        'p_start': start?.toUtc().toIso8601String(),
        'p_end': end?.toUtc().toIso8601String(),
        'p_sort': sortOrder,
      });

  Future<void> deleteAd(String adId) => _db.from('ads').delete().eq('id', adId);

  // ---------------- العروض ----------------

  Future<List<Offer>> familyOffers(String familyId) async {
    final rows = await _db.from('offers').select('*, products(name)').eq('family_id', familyId).order('created_at', ascending: false);
    return rows.map(Offer.fromMap).toList();
  }

  Future<void> createOffer({
    required String productId,
    required String familyId,
    required DiscountType type,
    required double value,
    required DateTime endAt,
    int? maxQty,
  }) =>
      _db.from('offers').insert({
        'product_id': productId,
        'family_id': familyId,
        'discount_type': type.db,
        'discount_value': value,
        'end_at': endAt.toUtc().toIso8601String(),
        'max_qty': maxQty,
      });

  Future<void> setOfferActive(String id, bool active) => _db.from('offers').update({'is_active': active}).eq('id', id);
  Future<void> deleteOffer(String id) => _db.from('offers').delete().eq('id', id);

  // ---------------- الكوبونات ----------------

  Future<List<Coupon>> coupons({String? familyId}) async {
    var q = _db.from('coupons').select();
    q = familyId == null ? q.isFilter('family_id', null) : q.eq('family_id', familyId);
    final rows = await q.order('created_at', ascending: false);
    return rows.map(Coupon.fromMap).toList();
  }

  Future<void> createCoupon({
    required String code,
    String? familyId,
    required DiscountType type,
    required double value,
    double minOrder = 0,
    int? usageLimit,
    DateTime? expiresAt,
  }) =>
      _db.from('coupons').insert({
        'code': code.trim().toUpperCase(),
        'family_id': familyId,
        'discount_type': type.db,
        'value': value,
        'min_order': minOrder,
        'usage_limit': usageLimit,
        'expires_at': expiresAt?.toUtc().toIso8601String(),
      });

  Future<void> setCouponActive(String id, bool active) => _db.from('coupons').update({'is_active': active}).eq('id', id);
  Future<void> deleteCoupon(String id) => _db.from('coupons').delete().eq('id', id);
}
