import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';
import '../models/catalog_models.dart';

/// ترتيب نتائج المنتجات
enum ProductSort {
  newest('الأحدث'),
  priceLow('الأقل سعرًا'),
  priceHigh('الأعلى سعرًا'),
  rating('الأعلى تقييمًا');

  const ProductSort(this.label);
  final String label;
}

/// فلاتر البحث (شاشة البحث + صفحة التصنيف)
class ProductFilter {
  const ProductFilter({
    this.query,
    this.categoryId,
    this.familyId,
    this.cityId,
    this.minPrice,
    this.maxPrice,
    this.minRating,
    this.onlyOpen = false,
    this.sort = ProductSort.newest,
  });

  final String? query;
  final int? categoryId;
  final String? familyId;
  final int? cityId;
  final double? minPrice;
  final double? maxPrice;
  final double? minRating;
  final bool onlyOpen;
  final ProductSort sort;

  ProductFilter copyWith({
    String? query,
    int? Function()? categoryId,
    int? Function()? cityId,
    double? Function()? minPrice,
    double? Function()? maxPrice,
    double? Function()? minRating,
    bool? onlyOpen,
    ProductSort? sort,
  }) =>
      ProductFilter(
        query: query ?? this.query,
        categoryId: categoryId != null ? categoryId() : this.categoryId,
        familyId: familyId,
        cityId: cityId != null ? cityId() : this.cityId,
        minPrice: minPrice != null ? minPrice() : this.minPrice,
        maxPrice: maxPrice != null ? maxPrice() : this.maxPrice,
        minRating: minRating != null ? minRating() : this.minRating,
        onlyOpen: onlyOpen ?? this.onlyOpen,
        sort: sort ?? this.sort,
      );

  int get activeCount => [categoryId, cityId, minPrice, maxPrice, minRating].where((e) => e != null).length + (onlyOpen ? 1 : 0);
}

/// تصفح الكتالوج: التصنيفات، المنتجات، الأسر.
///
/// سياسة products_read في قاعدة البيانات تضمن أن العميل يرى المعتمد فقط،
/// لذلك لا نحتاج فلترة الحالة هنا لشاشات العميل.
/// مرتبط بـ: الرئيسية، البحث، صفحة التصنيف، صفحة المنتج، صفحة متجر الأسرة.
class CatalogRepository {
  SupabaseClient get _db => Supabase.instance.client;

  /// الأعمدة المطلوبة مع العلاقات (صور، خيارات، أسرة، تصنيف، عروض)
  static const productSelect =
      '*, product_images(url, sort_order), product_variants(id, name, price, sort_order), '
      'families!inner(id, store_name, avatar_url, is_open, city_id, status), categories(name), offers(*)';

  Future<List<ProductCategory>> categories({bool includeInactive = false}) async {
    var q = _db.from('categories').select();
    if (!includeInactive) q = q.eq('is_active', true);
    final rows = await q.order('sort_order');
    return rows.map(ProductCategory.fromMap).toList();
  }

  /// قائمة منتجات معتمدة مع فلاتر وتحميل تدريجي (page تبدأ من 0)
  Future<List<Product>> products(ProductFilter f, {int page = 0}) async {
    var q = _db.from('products').select(productSelect).eq('moderation_status', 'approved').eq('families.status', 'approved');
    if (f.categoryId != null) q = q.eq('category_id', f.categoryId!);
    if (f.familyId != null) q = q.eq('family_id', f.familyId!);
    if (f.cityId != null) q = q.eq('families.city_id', f.cityId!);
    if (f.onlyOpen) q = q.eq('families.is_open', true).eq('is_available', true);
    if (f.minPrice != null) q = q.gte('price', f.minPrice!);
    if (f.maxPrice != null) q = q.lte('price', f.maxPrice!);
    if (f.minRating != null) q = q.gte('rating_avg', f.minRating!);
    if (f.query?.trim().isNotEmpty ?? false) {
      final s = f.query!.trim().replaceAll(',', ' ');
      q = q.or('name.ilike.%$s%,description.ilike.%$s%');
    }
    final from = page * AppConfig.pageSize;
    final ordered = switch (f.sort) {
      ProductSort.newest => q.order('created_at', ascending: false),
      ProductSort.priceLow => q.order('price', ascending: true),
      ProductSort.priceHigh => q.order('price', ascending: false),
      ProductSort.rating => q.order('rating_avg', ascending: false),
    };
    final rows = await ordered.range(from, from + AppConfig.pageSize - 1);
    return rows.map(Product.fromMap).toList();
  }

  /// المنتجات التي عليها عرض ساري (لقسم "عروض اليوم" وصفحة العروض)
  Future<List<Product>> offerProducts({int limit = 30}) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final rows = await _db
        .from('products')
        .select(productSelect.replaceFirst('offers(*)', 'offers!inner(*)'))
        .eq('moderation_status', 'approved')
        .eq('families.status', 'approved')
        .eq('offers.is_active', true)
        .lte('offers.start_at', now)
        .gte('offers.end_at', now)
        .limit(limit);
    return rows.map(Product.fromMap).where((p) => p.hasOffer).toList();
  }

  Future<Product?> productById(String id) async {
    final row = await _db.from('products').select(productSelect).eq('id', id).maybeSingle();
    return row == null ? null : Product.fromMap(row);
  }

  /// أسر معتمدة مرتبة بالتقييم (لقسم "أسر مميزة")
  Future<List<Family>> topFamilies({int limit = 10}) async {
    final rows = await _db
        .from('families')
        .select('*, cities(name)')
        .eq('status', 'approved')
        .order('rating_avg', ascending: false)
        .order('orders_count', ascending: false)
        .limit(limit);
    return rows.map(Family.fromMap).toList();
  }

  Future<Family?> familyById(String id) async {
    final row = await _db.from('families').select('*, cities(name)').eq('id', id).maybeSingle();
    return row == null ? null : Family.fromMap(row);
  }

  Future<List<Review>> productReviews(String productId) async {
    final rows = await _db.from('reviews').select().eq('product_id', productId).eq('is_visible', true).order('created_at', ascending: false).limit(30);
    return rows.map(Review.fromMap).toList();
  }

  Future<List<Review>> familyReviews(String familyId) async {
    final rows = await _db.from('reviews').select('*, products(name)').eq('family_id', familyId).order('created_at', ascending: false).limit(50);
    return rows.map(Review.fromMap).toList();
  }
}
