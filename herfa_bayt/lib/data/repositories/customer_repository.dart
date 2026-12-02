import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/catalog_models.dart';
import '../models/enums.dart';
import '../models/user_models.dart';
import 'catalog_repository.dart';

/// بيانات العميل الشخصية: المفضلة، متابعة الأسر، العناوين، البلاغات.
/// كل جدول هنا محمي بسياسة "صاحب الصف فقط" (user_id = auth.uid()).
/// مرتبط بـ: زر القلب في بطاقة المنتج، زر المتابعة في صفحة الأسرة، دفتر العناوين، نافذة الإبلاغ.
class CustomerRepository {
  SupabaseClient get _db => Supabase.instance.client;
  String get _uid => _db.auth.currentUser!.id;

  // ---------------- المفضلة ----------------
  Future<Set<String>> favoriteIds() async {
    final rows = await _db.from('favorites').select('product_id').eq('user_id', _uid);
    return rows.map((r) => r['product_id'] as String).toSet();
  }

  Future<void> setFavorite(String productId, bool value) async {
    if (value) {
      await _db.from('favorites').upsert({'user_id': _uid, 'product_id': productId});
    } else {
      await _db.from('favorites').delete().eq('user_id', _uid).eq('product_id', productId);
    }
  }

  Future<List<Product>> favoriteProducts() async {
    final rows = await _db
        .from('favorites')
        .select('products(${CatalogRepository.productSelect})')
        .eq('user_id', _uid)
        .order('created_at', ascending: false);
    return rows.where((r) => r['products'] != null).map((r) => Product.fromMap(Map<String, dynamic>.from(r['products']))).toList();
  }

  // ---------------- متابعة الأسر ----------------
  Future<bool> isFollowing(String familyId) async {
    final row = await _db.from('family_follows').select('family_id').eq('user_id', _uid).eq('family_id', familyId).maybeSingle();
    return row != null;
  }

  Future<void> setFollow(String familyId, bool value) async {
    if (value) {
      await _db.from('family_follows').upsert({'user_id': _uid, 'family_id': familyId});
    } else {
      await _db.from('family_follows').delete().eq('user_id', _uid).eq('family_id', familyId);
    }
  }

  // ---------------- العناوين ----------------
  Future<List<Address>> addresses() async {
    final rows = await _db.from('addresses').select('*, cities(name)').eq('user_id', _uid).order('is_default', ascending: false);
    return rows.map(Address.fromMap).toList();
  }

  Future<void> addAddress({required String label, required String details, int? cityId, bool isDefault = false}) async {
    if (isDefault) await _db.from('addresses').update({'is_default': false}).eq('user_id', _uid);
    await _db.from('addresses').insert({'user_id': _uid, 'label': label, 'details': details, 'city_id': cityId, 'is_default': isDefault});
  }

  Future<void> setDefaultAddress(int id) async {
    await _db.from('addresses').update({'is_default': false}).eq('user_id', _uid);
    await _db.from('addresses').update({'is_default': true}).eq('id', id);
  }

  Future<void> deleteAddress(int id) => _db.from('addresses').delete().eq('id', id);

  // ---------------- البلاغات ----------------
  Future<void> report({required ReportTarget target, required String targetId, required String reason, String? details}) =>
      _db.from('reports').insert({
        'reporter_id': _uid,
        'target_type': target.db,
        'target_id': targetId,
        'reason': reason,
        'details': details,
      });
}
