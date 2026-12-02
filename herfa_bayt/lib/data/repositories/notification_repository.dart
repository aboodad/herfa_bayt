import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/social_models.dart';

/// مركز الإشعارات داخل التطبيق + تسجيل توكن الجهاز لـ FCM.
///
/// الإشعارات تُنشأ في قاعدة البيانات تلقائيًا (مشغلات الطلبات والمنتجات والرسائل)،
/// ونفس الصف يُرسل Push عبر الدالة send-fcm-notification.
/// مرتبط بـ: أيقونة الجرس، شاشة الإشعارات، NotificationService.
class NotificationRepository {
  SupabaseClient get _db => Supabase.instance.client;
  String? get _uid => _db.auth.currentUser?.id;

  /// الإشعارات الشخصية + رسائل البث العامة، مرتبة بالأحدث
  Future<List<AppNotification>> inbox() async {
    final personal = await _db.from('notifications').select().eq('user_id', _uid!).order('created_at', ascending: false).limit(60);
    final broadcasts = await _db.from('broadcasts').select().order('created_at', ascending: false).limit(20);
    final all = [
      ...personal.map(AppNotification.fromMap),
      ...broadcasts.map(AppNotification.fromBroadcast),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return all;
  }

  /// عدد غير المقروء لحظيًا (للشارة على أيقونة الجرس)
  Stream<int> unreadCount() => _db
      .from('notifications')
      .stream(primaryKey: ['id'])
      .eq('user_id', _uid!)
      .map((rows) => rows.where((r) => r['is_read'] != true).length);

  Future<void> markRead(int id) => _db.from('notifications').update({'is_read': true}).eq('id', id);
  Future<void> markAllRead() => _db.from('notifications').update({'is_read': true}).eq('user_id', _uid!).eq('is_read', false);

  /// حفظ توكن FCM للجهاز الحالي (upsert لأن التوكن فريد)
  Future<void> registerDevice(String token, String platform) => _db.from('user_devices').upsert(
        {'user_id': _uid, 'fcm_token': token, 'platform': platform, 'updated_at': DateTime.now().toIso8601String()},
        onConflict: 'fcm_token',
      );

  Future<void> removeDevice(String token) => _db.from('user_devices').delete().eq('fcm_token', token);
}
