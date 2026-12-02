import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/social_models.dart';
import '../../../data/repositories/repos.dart';
import '../../../state/session_controller.dart';

/// قائمة المحادثات لكل الأدوار مع تبويبي "الطلبات" (عميل↔أسرة) و"الدعم" (أسرة↔إدارة).
///  - العميل: محادثاته مع الأسر فقط
///  - الأسرة: محادثات العملاء + تذاكر الدعم مع الإدارة، وزر لفتح تذكرة جديدة
///  - الأدمن: صندوق تذاكر الدعم من كل الأسر (يُعرض أيضًا داخل لوحة الأدمن)
/// مرتبط بـ: الدالة my_conversations، ChatScreen.
class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key, this.embedded = false, this.onlySupport = false});
  final bool embedded; // داخل لوحة الأدمن بدون AppBar
  final bool onlySupport;

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  late Future<List<Conversation>> _future = Repos.chat.myConversations();
  void _reload() => setState(() => _future = Repos.chat.myConversations());

  Future<void> _newTicket() async {
    final subject = await askReason(
      context,
      title: 'تذكرة دعم جديدة',
      hint: 'موضوع الاستفسار',
      quick: const ['مراجعة منتج', 'مشكلة في طلب', 'تعديل بيانات المتجر', 'طلب إعلان مميز'],
    );
    if (subject == null) return;
    try {
      final id = await Repos.chat.start(type: ConversationType.familyAdmin, subject: subject);
      if (mounted) await context.push('/chat/$id');
      _reload();
    } catch (e) {
      if (mounted) Toast.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = context.select<SessionController, UserRole?>((s) => s.role);
    final showTabs = role == UserRole.family && !widget.onlySupport;

    Widget list(List<Conversation> items, String empty) => RefreshIndicator(
          onRefresh: () async => _reload(),
          child: items.isEmpty
              ? ListView(children: [SizedBox(height: 420, child: EmptyState(icon: Icons.chat_bubble_outline_rounded, title: empty))])
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => Divider(color: context.line, indent: 76),
                  itemBuilder: (_, i) => _ConversationTile(c: items[i], onReturn: _reload),
                ),
        );

    final body = AsyncView<List<Conversation>>(
      future: _future,
      onRetry: _reload,
      builder: (all) {
        if (!showTabs) {
          final items = widget.onlySupport || role == UserRole.admin ? all.where((c) => c.isSupport).toList() : all;
          return list(items, role == UserRole.admin ? 'لا توجد تذاكر دعم' : 'لا توجد محادثات بعد');
        }
        return TabBarView(children: [
          list(all.where((c) => !c.isSupport).toList(), 'لا توجد محادثات مع العملاء'),
          list(all.where((c) => c.isSupport).toList(), 'لا توجد تذاكر دعم'),
        ]);
      },
    );

    final fab = role == UserRole.family
        ? FloatingActionButton.extended(onPressed: _newTicket, icon: const Icon(Icons.support_agent_outlined), label: const Text('مراسلة الإدارة'))
        : null;

    if (widget.embedded) return Scaffold(body: body, floatingActionButton: fab);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('المحادثات'),
          bottom: showTabs ? const TabBar(tabs: [Tab(text: 'العملاء'), Tab(text: 'الدعم')]) : null,
        ),
        floatingActionButton: fab,
        body: body,
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({required this.c, required this.onReturn});
  final Conversation c;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        onTap: () async {
          await context.push('/chat/${c.id}');
          onReturn();
        },
        leading: c.isSupport && c.otherName.contains('إدارة')
            ? const CircleAvatar(radius: 24, backgroundColor: AppColors.indigo, child: Icon(Icons.support_agent_rounded, color: Colors.white))
            : AppAvatar(url: c.otherAvatar, name: c.otherName, size: 48),
        title: Row(children: [
          Expanded(child: Text(c.otherName, style: context.text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
          Text(Fmt.ago(c.lastMessageAt), style: context.text.bodySmall),
        ]),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (c.subject != null || c.orderCode != null)
            Text(c.subject ?? 'طلب ${c.orderCode}', style: context.text.labelMedium?.copyWith(color: AppColors.terracottaDeep)),
          Row(children: [
            Expanded(
              child: Text(c.lastMessage ?? 'ابدأ المحادثة',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(
                      fontWeight: c.unread ? FontWeight.w700 : null, color: c.unread ? context.colors.onSurface : null)),
            ),
            if (c.isSupport) StatusPill(label: c.status.label, color: c.status.color, dense: true),
            if (c.unread) Container(margin: const EdgeInsetsDirectional.only(start: 6), width: 9, height: 9, decoration: const BoxDecoration(color: AppColors.terracotta, shape: BoxShape.circle)),
          ]),
        ]),
      );
}
