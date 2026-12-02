import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/json_utils.dart';
import '../models/user_models.dart';

/// قراءة وتعديل إعدادات التطبيق (جدول app_settings) والصفحات الثابتة (app_pages).
/// القراءة متاحة للجميع، والتعديل للأدمن فقط (سياسة settings_admin).
/// مرتبط بـ: شاشة إعدادات التسجيل للأدمن، شاشة الدخول، صفحات "من نحن" والشروط.
class SettingsRepository {
  SupabaseClient get _db => Supabase.instance.client;

  Future<Json?> _get(String key) async {
    final row = await _db.from('app_settings').select('value').eq('key', key).maybeSingle();
    return asJson(row?['value']);
  }

  Future<AuthSettings> authSettings() async => AuthSettings.fromMap(await _get('auth'));
  Future<ChatSettings> chatSettings() async => ChatSettings.fromMap(await _get('chat'));
  Future<int> autoCancelHours() async => asInt((await _get('orders'))?['auto_cancel_hours'], 24);

  Future<void> saveAuthSettings(AuthSettings s) => _db.from('app_settings').update({'value': s.toMap()}).eq('key', 'auth');
  Future<void> saveChatSettings(ChatSettings s) => _db.from('app_settings').update({'value': s.toMap()}).eq('key', 'chat');
  Future<void> saveAutoCancelHours(int h) =>
      _db.from('app_settings').update({'value': {'auto_cancel_hours': h}}).eq('key', 'orders');

  Future<({String title, String content})?> page(String slug) async {
    final row = await _db.from('app_pages').select().eq('slug', slug).maybeSingle();
    return row == null ? null : (title: row['title'] as String, content: row['content'] as String);
  }

  Future<void> savePage(String slug, String title, String content) =>
      _db.from('app_pages').upsert({'slug': slug, 'title': title, 'content': content, 'updated_at': DateTime.now().toIso8601String()});

  Future<List<City>> cities() async {
    final rows = await _db.from('cities').select().order('sort_order');
    return rows.map(City.fromMap).toList();
  }
}
