import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/services/storage_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/social_models.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/session_controller.dart';
import '../report_sheet.dart';

/// شاشة المحادثة (عميل↔أسرة أو أسرة↔إدارة).
///
/// الرسائل تصل لحظيًا (Supabase Realtime stream). يدعم النص والصور وبطاقات المنتجات.
/// فقاعات المستخدم بلون التيراكوتا الفاتح، والطرف الآخر بلون السطح، باتجاه RTL.
/// الصور في مجلد خاص (chat-media) وتُعرض عبر روابط مؤقتة موقعة.
/// الأدمن يستطيع تغيير حالة تذكرة الدعم (مفتوحة/قيد المعالجة/مغلقة).
/// مرتبط بـ: ChatRepository، المشغلان before_message_insert و after_message_insert.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.conversationId});
  final String conversationId;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _text = TextEditingController();
  late final Stream<List<ChatMessage>> _messages = Repos.chat.messages(widget.conversationId);
  Conversation? _conv;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _loadMeta();
    Repos.chat.markRead(widget.conversationId).ignore();
  }

  Future<void> _loadMeta() async {
    final c = await Repos.chat.conversation(widget.conversationId);
    if (mounted) setState(() => _conv = c);
  }

  Future<void> _send() async {
    final t = _text.text.trim();
    if (t.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await Repos.chat.sendText(widget.conversationId, t);
      _text.clear();
      Repos.chat.markRead(widget.conversationId).ignore();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _sendImage() async {
    final f = await StorageService.pickImage();
    if (f == null) return;
    setState(() => _sending = true);
    try {
      await Repos.chat.sendImage(widget.conversationId, f);
    } catch (e) {
      if (mounted) Toast.error(context, e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _menu(String v) async {
    try {
      switch (v) {
        case 'block':
          if (await confirmAction(context, title: 'حظر المحادثة؟', message: 'لن يستطيع أي طرف إرسال رسائل جديدة.', danger: true, confirm: 'حظر')) {
            await Repos.chat.setBlocked(widget.conversationId, true);
          }
        case 'unblock':
          await Repos.chat.setBlocked(widget.conversationId, false);
        case 'report':
          if (mounted) await showReportSheet(context, target: ReportTarget.conversation, targetId: widget.conversationId);
        default:
          await Repos.chat.setStatus(widget.conversationId, ConversationStatus.values.firstWhere((s) => s.db == v));
      }
      await _loadMeta();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  void dispose() {
    Repos.chat.markRead(widget.conversationId).ignore();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = context.select<SessionController, String?>((s) => s.userId);
    final role = context.select<SessionController, UserRole?>((s) => s.role);
    final c = _conv;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(children: [
          if (c?.isSupport == true && c!.otherName.contains('إدارة'))
            const CircleAvatar(radius: 18, backgroundColor: AppColors.indigo, child: Icon(Icons.support_agent_rounded, color: Colors.white, size: 18))
          else
            AppAvatar(url: c?.otherAvatar, name: c?.otherName ?? '', size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c?.otherName ?? '', style: context.text.titleSmall, overflow: TextOverflow.ellipsis),
              if (c?.subject != null || c?.orderCode != null)
                Text(c?.subject ?? 'طلب ${c?.orderCode}', style: context.text.bodySmall, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ]),
        actions: [
          if (c?.isSupport == true) Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: StatusPill(label: c!.status.label, color: c.status.color, dense: true)),
          PopupMenuButton<String>(
            onSelected: _menu,
            itemBuilder: (_) => [
              if (role == UserRole.admin && c?.isSupport == true)
                for (final s in ConversationStatus.values)
                  if (s != c!.status) PopupMenuItem(value: s.db, child: Text('تحويل إلى: ${s.label}')),
              if (c?.isSupport != true) ...[
                PopupMenuItem(value: c?.blocked == true ? 'unblock' : 'block', child: Text(c?.blocked == true ? 'إلغاء الحظر' : 'حظر')),
                const PopupMenuItem(value: 'report', child: Text('إبلاغ')),
              ],
            ],
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: StreamBuilder<List<ChatMessage>>(
            stream: _messages,
            builder: (context, snap) {
              if (!snap.hasData) return const AppLoader();
              final msgs = snap.data!.reversed.toList();
              if (msgs.isEmpty) {
                return EmptyState(
                  icon: Icons.waving_hand_outlined,
                  title: 'ابدأ المحادثة',
                  message: c?.isSupport == true ? 'اكتب استفسارك وسيرد فريق الإدارة' : 'أرقام الجوال والروابط تُخفى تلقائيًا قبل الطلب لحمايتك',
                );
              }
              return ListView.builder(
                reverse: true,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                itemCount: msgs.length,
                itemBuilder: (_, i) {
                  final m = msgs[i];
                  final mine = m.senderId == me;
                  final showDay = i == msgs.length - 1 || !_sameDay(msgs[i + 1].createdAt, m.createdAt);
                  return Column(children: [
                    if (showDay)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(Fmt.date(m.createdAt), style: context.text.labelMedium),
                      ),
                    _Bubble(message: m, mine: mine).animate().fadeIn(duration: 200.ms).slideY(begin: .15, duration: 200.ms),
                  ]);
                },
              );
            },
          ),
        ),
        if (c?.blocked == true)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            color: AppColors.error.withValues(alpha: .08),
            child: const Text('هذه المحادثة محظورة', textAlign: TextAlign.center),
          )
        else
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
              decoration: BoxDecoration(color: context.colors.surface, border: Border(top: BorderSide(color: context.line))),
              child: Row(children: [
                IconButton(onPressed: _sending ? null : _sendImage, icon: const Icon(Icons.image_outlined), tooltip: 'إرسال صورة'),
                Expanded(
                  child: TextField(
                    controller: _text,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.newline,
                    decoration: const InputDecoration(hintText: 'اكتب رسالة…', isDense: true),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filled(
                  onPressed: _sending ? null : _send,
                  style: IconButton.styleFrom(backgroundColor: AppColors.terracotta),
                  icon: _sending
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.send_rounded, color: Colors.white),
                ),
              ]),
            ),
          ),
      ]),
    );
  }

  bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.mine});
  final ChatMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final bg = mine ? AppColors.terracotta.withValues(alpha: context.isDark ? .35 : .14) : context.colors.surface;
    const r = Radius.circular(18);
    return Align(
      // في RTL: رسائلي على اليمين (البداية)، والطرف الآخر على اليسار
      alignment: mine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .76),
        padding: message.type == MessageType.image ? const EdgeInsets.all(4) : const EdgeInsets.fromLTRB(14, 10, 14, 8),
        decoration: BoxDecoration(
          color: bg,
          border: mine ? null : Border.all(color: context.line),
          borderRadius: BorderRadiusDirectional.only(
            topStart: r,
            topEnd: r,
            bottomStart: mine ? const Radius.circular(4) : r,
            bottomEnd: mine ? r : const Radius.circular(4),
          ),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
          switch (message.type) {
            MessageType.image => _ChatImage(path: message.attachmentPath ?? ''),
            MessageType.product => InkWell(
                onTap: () => context.push('/product/${message.productId}'),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.shopping_bag_outlined, size: 18, color: AppColors.terracotta),
                  const SizedBox(width: 6),
                  Flexible(child: Text(message.body ?? 'منتج', style: context.text.titleSmall?.copyWith(decoration: TextDecoration.underline))),
                ]),
              ),
            _ => Text(message.body ?? '', style: context.text.bodyMedium),
          },
          const SizedBox(height: 2),
          Padding(
            padding: message.type == MessageType.image ? const EdgeInsets.fromLTRB(8, 0, 8, 4) : EdgeInsets.zero,
            child: Text(Fmt.time(message.createdAt), style: context.text.bodySmall?.copyWith(fontSize: 10)),
          ),
        ]),
      ),
    );
  }
}

/// صورة محادثة خاصة: نطلب رابطًا موقعًا مؤقتًا ثم نعرضها
class _ChatImage extends StatelessWidget {
  const _ChatImage({required this.path});
  final String path;

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
        future: StorageService.signedChatUrl(path),
        builder: (_, s) => SizedBox(
          width: 220,
          height: 220,
          child: s.hasData ? HerfaImage(url: s.data, radius: const BorderRadius.all(Radius.circular(14))) : const Skeleton(),
        ),
      );
}
