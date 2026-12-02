import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/storage_service.dart';
import '../models/enums.dart';
import '../models/social_models.dart';

/// المحادثات داخل التطبيق: عميل ↔ أسرة، وأسرة ↔ إدارة (تذاكر دعم).
///
/// الرسائل تصل لحظيًا عبر Supabase Realtime (stream).
/// قبل وجود طلب بين العميل والأسرة تُخفى الأرقام والروابط تلقائيًا
/// (المشغل before_message_insert) لمنع سحب العملاء خارج المنصة.
/// مرتبط بـ: قائمة المحادثات، شاشة المحادثة، زر "راسل الأسرة"، زر "تواصل مع الإدارة".
class ChatRepository {
  SupabaseClient get _db => Supabase.instance.client;
  String get myId => _db.auth.currentUser!.id;

  Future<List<Conversation>> myConversations() async {
    final rows = await _db.rpc('my_conversations') as List;
    return rows.map((r) => Conversation.fromMap(Map<String, dynamic>.from(r))).toList();
  }

  /// بدء محادثة أو فتح المفتوحة. يعيد معرف المحادثة
  Future<String> start({
    required ConversationType type,
    String? familyId,
    String? orderId,
    String? productId,
    String? subject,
  }) async =>
      await _db.rpc('start_conversation', params: {
        'p_type': type.db,
        'p_family_id': familyId,
        'p_order_id': orderId,
        'p_product_id': productId,
        'p_subject': subject,
      }) as String;

  Future<Conversation?> conversation(String id) async {
    final all = await myConversations();
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// بث الرسائل لحظيًا
  Stream<List<ChatMessage>> messages(String conversationId) => _db
      .from('messages')
      .stream(primaryKey: ['id'])
      .eq('conversation_id', conversationId)
      .order('created_at')
      .map((rows) => rows.map(ChatMessage.fromMap).toList());

  Future<void> sendText(String conversationId, String text) =>
      _db.from('messages').insert({'conversation_id': conversationId, 'sender_id': myId, 'type': 'text', 'body': text.trim()});

  Future<void> sendProduct(String conversationId, String productId, String productName) => _db.from('messages').insert(
      {'conversation_id': conversationId, 'sender_id': myId, 'type': 'product', 'product_id': productId, 'body': productName});

  Future<void> sendImage(String conversationId, XFile file) async {
    final path = await StorageService.uploadChatMedia(conversationId, file);
    await _db.from('messages').insert({'conversation_id': conversationId, 'sender_id': myId, 'type': 'image', 'attachment_url': path});
  }

  Future<void> markRead(String conversationId) => _db.rpc('mark_conversation_read', params: {'p_conversation_id': conversationId});

  Future<void> setBlocked(String conversationId, bool block) =>
      _db.rpc('set_conversation_block', params: {'p_conversation_id': conversationId, 'p_block': block});

  /// تغيير حالة تذكرة الدعم (للأدمن)
  Future<void> setStatus(String conversationId, ConversationStatus status) =>
      _db.rpc('set_conversation_status', params: {'p_conversation_id': conversationId, 'p_status': status.db});
}
