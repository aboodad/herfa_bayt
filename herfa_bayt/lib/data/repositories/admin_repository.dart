import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/catalog_models.dart';
import '../models/enums.dart';
import '../models/json_utils.dart';
import '../models/social_models.dart';
import '../models/user_models.dart';

/// عمليات لوحة الأدمن: الإحصائيات، طوابير المراجعة، التصنيفات، المستخدمون، البلاغات، البث.
/// كل دالة RPC هنا تتحقق داخليًا من is_admin() وترفض غير الأدمن.
/// مرتبط بـ: كل شاشات features/admin.
class AdminRepository {
  SupabaseClient get _db => Supabase.instance.client;

  Future<Json> dashboardStats() async => Map<String, dynamic>.from(await _db.rpc('admin_dashboard_stats') as Map);

  // ---------------- مراجعة المنتجات ----------------
  /// المنتجات الجديدة + التعديلات المعلقة على منتجات معتمدة
  Future<List<Product>> productQueue() async {
    final rows = await _db
        .from('products')
        .select('*, product_images(url, sort_order), product_variants(id, name, price, sort_order), '
            'families(id, store_name, avatar_url, is_open, city_id), categories(name)')
        .or('moderation_status.eq.pending_review,pending_changes.not.is.null')
        .order('updated_at', ascending: true);
    return rows.map(Product.fromMap).toList();
  }

  Future<void> moderateProduct(String productId, bool approve, {String? reason}) =>
      _db.rpc('moderate_product', params: {'p_product_id': productId, 'p_approve': approve, 'p_reason': reason});

  // ---------------- اعتماد الأسر ----------------
  Future<List<Family>> families({FamilyStatus? status}) async {
    var q = _db.from('families').select('*, cities(name)');
    if (status != null) q = q.eq('status', status.db);
    final rows = await q.order('created_at', ascending: false);
    return rows.map(Family.fromMap).toList();
  }

  Future<void> moderateFamily(String familyId, bool approve, {String? reason}) =>
      _db.rpc('moderate_family', params: {'p_family_id': familyId, 'p_approve': approve, 'p_reason': reason});

  // ---------------- التصنيفات ----------------
  Future<void> saveCategory(ProductCategory c, {int? id}) async {
    if (id == null) {
      await _db.from('categories').insert(c.toMap());
    } else {
      await _db.from('categories').update(c.toMap()).eq('id', id);
    }
  }

  Future<void> setCategoryActive(int id, bool active) => _db.from('categories').update({'is_active': active}).eq('id', id);

  /// حفظ ترتيب التصنيفات بعد السحب والإفلات
  Future<void> reorderCategories(List<int> idsInOrder) async {
    for (var i = 0; i < idsInOrder.length; i++) {
      await _db.from('categories').update({'sort_order': i + 1}).eq('id', idsInOrder[i]);
    }
  }

  // ---------------- المستخدمون ----------------
  Future<List<Profile>> users({String? search, UserRole? role}) async {
    var q = _db.from('profiles').select();
    if (role != null) q = q.eq('role', role.db);
    if (search?.trim().isNotEmpty ?? false) q = q.or('full_name.ilike.%${search!.trim()}%,phone.ilike.%${search.trim()}%');
    final rows = await q.order('created_at', ascending: false).limit(100);
    return rows.map(Profile.fromMap).toList();
  }

  Future<void> setUserSuspended(String userId, bool suspended, {String? reason}) => _db.rpc('set_user_status',
      params: {'p_user_id': userId, 'p_status': suspended ? 'suspended' : 'active', 'p_reason': reason});

  // ---------------- البلاغات ----------------
  Future<List<Report>> reports({ReportStatus? status}) async {
    var q = _db.from('reports').select();
    if (status != null) q = q.eq('status', status.db);
    final rows = await q.order('created_at', ascending: false);
    return rows.map(Report.fromMap).toList();
  }

  Future<void> resolveReport(String id, ReportStatus status, {String? note}) =>
      _db.rpc('resolve_report', params: {'p_report_id': id, 'p_status': status.db, 'p_note': note});

  Future<void> setReviewVisible(String reviewId, bool visible) => _db.from('reviews').update({'is_visible': visible}).eq('id', reviewId);

  // ---------------- البث وسجل التدقيق ----------------
  Future<void> broadcast(String title, String body, BroadcastAudience audience) =>
      _db.from('broadcasts').insert({'title': title, 'body': body, 'audience': audience.db, 'created_by': _db.auth.currentUser!.id});

  Future<List<Json>> broadcastsHistory() async =>
      List<Json>.from(await _db.from('broadcasts').select().order('created_at', ascending: false).limit(30));

  Future<List<Json>> auditLog() async =>
      List<Json>.from(await _db.from('audit_logs').select().order('created_at', ascending: false).limit(100));
}
