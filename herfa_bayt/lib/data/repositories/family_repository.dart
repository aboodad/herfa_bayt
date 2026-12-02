import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/catalog_models.dart';
import '../models/json_utils.dart';

/// بيانات المنتج كما يدخلها نموذج الأسرة (قبل الحفظ)
class ProductDraft {
  ProductDraft({
    this.id,
    required this.name,
    required this.categoryId,
    required this.price,
    this.description,
    this.prepTimeText,
    this.stockQty,
    this.isAvailable = true,
    this.images = const [],
    this.variants = const [],
  });

  final String? id; // null = منتج جديد
  final String name;
  final int categoryId;
  final double price;
  final String? description;
  final String? prepTimeText;
  final int? stockQty;
  final bool isAvailable;
  final List<String> images; // روابط بعد الرفع
  final List<ProductVariant> variants;
}

/// عمليات متجر الأسرة المنتجة: إنشاء المتجر، إدارة المنتجات، الإحصائيات.
///
/// إضافة منتج: تُحفظ بحالة pending_review دائمًا (المشغل guard_product_insert).
/// تعديل منتج معتمد: تُحفظ التغييرات في pending_changes وتبقى النسخة الحالية ظاهرة
/// حتى يعتمدها الأدمن (المشغل guard_product_update).
/// مرتبط بـ: إعداد المتجر، لوحة الأسرة، منتجاتي، نموذج المنتج، إعدادات المتجر.
class FamilyRepository {
  SupabaseClient get _db => Supabase.instance.client;

  Future<Family?> myFamily() async {
    final row = await _db.from('families').select('*, cities(name)').eq('owner_id', _db.auth.currentUser!.id).maybeSingle();
    return row == null ? null : Family.fromMap(row);
  }

  /// إنشاء متجر جديد (يدخل طابور اعتماد الأدمن)
  Future<void> createStore({
    required String storeName,
    required String whatsapp,
    required int cityId,
    String? bio,
    String? story,
    String? avatarUrl,
    String? coverUrl,
  }) =>
      _db.from('families').insert({
        'owner_id': _db.auth.currentUser!.id,
        'store_name': storeName.trim(),
        'whatsapp_number': whatsapp.trim(),
        'city_id': cityId,
        'bio': bio,
        'story': story,
        'avatar_url': avatarUrl,
        'cover_url': coverUrl,
      });

  Future<void> updateStore(String familyId, Json values) => _db.from('families').update(values).eq('id', familyId);

  Future<List<Product>> myProducts(String familyId) async {
    final rows = await _db
        .from('products')
        .select('*, product_images(url, sort_order), product_variants(id, name, price, sort_order), categories(name), offers(*)')
        .eq('family_id', familyId)
        .order('created_at', ascending: false);
    return rows.map(Product.fromMap).toList();
  }

  /// حفظ منتج جديد أو تعديل منتج قائم مع صوره وخياراته
  Future<void> saveProduct(String familyId, ProductDraft d) async {
    final values = {
      'family_id': familyId,
      'category_id': d.categoryId,
      'name': d.name.trim(),
      'description': d.description?.trim(),
      'price': d.price,
      'prep_time_text': d.prepTimeText?.trim(),
      'stock_qty': d.stockQty,
      'is_available': d.isAvailable,
    };

    final String productId;
    if (d.id == null) {
      final row = await _db.from('products').insert(values).select('id').single();
      productId = row['id'];
    } else {
      productId = d.id!;
      await _db.from('products').update(values).eq('id', productId);
    }

    // استبدال الصور والخيارات بالكامل (أبسط وأوضح من المقارنة عنصرًا عنصرًا)
    await _db.from('product_images').delete().eq('product_id', productId);
    if (d.images.isNotEmpty) {
      await _db.from('product_images').insert([
        for (var i = 0; i < d.images.length; i++) {'product_id': productId, 'url': d.images[i], 'sort_order': i},
      ]);
    }
    await _db.from('product_variants').delete().eq('product_id', productId);
    if (d.variants.isNotEmpty) {
      await _db.from('product_variants').insert([
        for (var i = 0; i < d.variants.length; i++)
          {'product_id': productId, 'name': d.variants[i].name, 'price': d.variants[i].price, 'sort_order': i},
      ]);
    }
  }

  /// تحديث سريع للتوفر أو المخزون (لا يحتاج مراجعة)
  Future<void> setAvailability(String productId, bool available) =>
      _db.from('products').update({'is_available': available}).eq('id', productId);

  Future<void> deleteProduct(String productId) => _db.from('products').delete().eq('id', productId);

  /// أرقام لوحة الأسرة (دالة family_dashboard_stats)
  Future<Json> dashboardStats() async => Map<String, dynamic>.from(await _db.rpc('family_dashboard_stats') as Map);
}
