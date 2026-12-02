import 'enums.dart';
import 'json_utils.dart';

/// عنصر في قائمة المحادثات (ما تعيده الدالة my_conversations).
class Conversation {
  const Conversation({
    required this.id,
    required this.type,
    required this.status,
    required this.otherName,
    required this.lastMessageAt,
    this.subject,
    this.otherAvatar,
    this.lastMessage,
    this.unread = false,
    this.orderCode,
    this.familyId,
    this.blocked = false,
  });

  final String id;
  final ConversationType type;
  final ConversationStatus status;
  final String otherName;
  final DateTime lastMessageAt;
  final String? subject;
  final String? otherAvatar;
  final String? lastMessage;
  final bool unread;
  final String? orderCode;
  final String? familyId;
  final bool blocked;

  bool get isSupport => type == ConversationType.familyAdmin;

  factory Conversation.fromMap(Json m) => Conversation(
        id: m['id'],
        type: ConversationType.from(m['type']),
        status: ConversationStatus.from(m['status']),
        otherName: m['other_name'] ?? '',
        lastMessageAt: asDate(m['last_message_at']) ?? DateTime.now(),
        subject: m['subject'],
        otherAvatar: m['other_avatar'],
        lastMessage: m['last_message'],
        unread: m['unread'] == true,
        orderCode: m['order_code'],
        familyId: m['family_id'],
        blocked: m['blocked'] == true,
      );
}

/// رسالة داخل محادثة (جدول messages).
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.type,
    required this.createdAt,
    this.body,
    this.attachmentPath,
    this.productId,
  });

  final int id;
  final String conversationId;
  final String senderId;
  final MessageType type;
  final DateTime createdAt;
  final String? body;
  final String? attachmentPath;
  final String? productId;

  factory ChatMessage.fromMap(Json m) => ChatMessage(
        id: asInt(m['id']),
        conversationId: m['conversation_id'],
        senderId: m['sender_id'],
        type: MessageType.from(m['type']),
        createdAt: asDate(m['created_at']) ?? DateTime.now(),
        body: m['body'],
        attachmentPath: m['attachment_url'],
        productId: m['product_id'],
      );
}

/// إشعار داخل التطبيق (جدول notifications) — نفس الإشعار يُرسل Push عبر FCM.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.data,
    required this.isRead,
    required this.createdAt,
  });

  final int id;
  final String title;
  final String body;
  final String type;
  final Json data;
  final bool isRead;
  final DateTime createdAt;

  factory AppNotification.fromMap(Json m) => AppNotification(
        id: asInt(m['id']),
        title: m['title'] ?? '',
        body: m['body'] ?? '',
        type: m['type'] ?? 'system',
        data: asJson(m['data']) ?? const {},
        isRead: m['is_read'] == true,
        createdAt: asDate(m['created_at']) ?? DateTime.now(),
      );

  /// إشعار بث عام من الإدارة يُعرض في نفس القائمة
  factory AppNotification.fromBroadcast(Json m) => AppNotification(
        id: -asInt(m['id']),
        title: m['title'] ?? '',
        body: m['body'] ?? '',
        type: 'broadcast',
        data: const {},
        isRead: true,
        createdAt: asDate(m['created_at']) ?? DateTime.now(),
      );
}

/// بلاغ (جدول reports)
class Report {
  const Report({
    required this.id,
    required this.targetType,
    required this.targetId,
    required this.reason,
    required this.status,
    required this.createdAt,
    this.details,
    this.adminNote,
  });

  final String id;
  final ReportTarget targetType;
  final String targetId;
  final String reason;
  final ReportStatus status;
  final DateTime createdAt;
  final String? details;
  final String? adminNote;

  factory Report.fromMap(Json m) => Report(
        id: m['id'],
        targetType: ReportTarget.from(m['target_type']),
        targetId: m['target_id'],
        reason: m['reason'] ?? '',
        status: ReportStatus.from(m['status']),
        createdAt: asDate(m['created_at']) ?? DateTime.now(),
        details: m['details'],
        adminNote: m['admin_note'],
      );
}
